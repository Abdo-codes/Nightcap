import AppKit
import ComposableArchitecture
import Foundation
import Sharing

@Reducer
struct AppFeature {
    @ObservableState
    struct State: Equatable {
        @Shared(.fileStorage(.documentsDirectory.appending(component: "watched-apps.json")))
        var watchedApps: [WatchedApp] = []
        /// Times a watched app kept the Mac awake and then quit. Stays on this Mac.
        @Shared(.appStorage("completedAwakeSessions"))
        var completedAwakeSessions = 0
        @Shared(.appStorage("hasSeenWelcome"))
        var hasSeenWelcome = false
        @Shared(.appStorage("allowsSleepOnLowBattery"))
        var allowsSleepOnLowBattery = false
        var powerSource = PowerSource.mains
        var runningWatchedIDs: Set<String> = []
        var runningAppCandidates: [WatchedApp] = []
        var launchAtLoginStatus: LaunchAtLoginStatus = .unknown
        var launchAtLoginFailed = false
        var assertionHeld = false

        /// People who already have a list know where Nightcap is.
        var isFirstRun: Bool { !hasSeenWelcome && watchedApps.isEmpty }

        /// A watched app is running, but macOS refused the request to stay awake.
        var assertionFailed: Bool { shouldHoldAssertion && !assertionHeld }

        /// A watched app is running, but the battery limit the user turned on wins.
        var isReleasedForBattery: Bool {
            !runningWatchedIDs.isEmpty && allowsSleepOnLowBattery && powerSource.isLow
        }

        var shouldHoldAssertion: Bool { !runningWatchedIDs.isEmpty && !isReleasedForBattery }

        var activeAppNames: [String] {
            watchedApps.filter { runningWatchedIDs.contains($0.bundleID) }.map(\.displayName)
        }
    }

    enum Action {
        case onAppear
        case lifecycleEvent(AppLifecycleClient.Event)
        case reconcile
        case runningAppCandidatesRefreshRequested
        case addAppRequested(WatchedApp)
        case removeAppRequested(WatchedApp.ID)
        case observationToggled(WatchedApp.ID, Bool)
        case pauseUntilMorningTapped(WatchedApp.ID)
        case powerSourceChanged(PowerSource)
        case lowBatterySleepToggled(Bool)
        case launchAtLoginToggled(Bool)
        case launchAtLoginStatusUpdated(LaunchAtLoginStatus)
        case launchAtLoginChangeFailed(LaunchAtLoginStatus)
        case welcomeShown
        case welcomeBecameActive
        case quitTapped
    }

    /// Ask for a rating only after Nightcap has done its job this many times.
    static let sessionsBeforeReview = 3
    /// Pause Until Morning ends at 6 in the user's time zone.
    static let morningHour = 6

    private enum CancelID { case lifecycle, launchAtLogin, powerSource, resume }

    @Dependency(\.appLifecycleClient) var lifecycle
    @Dependency(\.calendar) var calendar
    @Dependency(\.continuousClock) var clock
    @Dependency(\.date) var date
    @Dependency(\.powerSourceClient) var powerSource
    @Dependency(\.powerAssertionClient) var assertion
    @Dependency(\.launchAtLoginClient) var launchAtLogin
    @Dependency(\.appQuitterClient) var quitter
    @Dependency(\.reviewPromptClient) var reviewPrompt

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                state.launchAtLoginStatus = launchAtLogin.status()
                state.powerSource = powerSource.current()
                reconcileRunning(&state)
                refreshRunningAppCandidates(&state)
                return .merge(
                    .run { send in
                        for await event in lifecycle.events() {
                            await send(.lifecycleEvent(event))
                        }
                    }
                    .cancellable(id: CancelID.lifecycle, cancelInFlight: true),
                    .run { send in
                        for await source in powerSource.changes() {
                            await send(.powerSourceChanged(source))
                        }
                    }
                    .cancellable(id: CancelID.powerSource, cancelInFlight: true),
                    scheduleResume(state)
                )

            case .lifecycleEvent(.menuOpened), .welcomeBecameActive:
                // The user can approve or remove the login item in System Settings.
                let status = launchAtLogin.status()
                if status != state.launchAtLoginStatus { state.launchAtLoginFailed = false }
                state.launchAtLoginStatus = status
                return .none

            case .lifecycleEvent(.wake), .lifecycleEvent(.timeChanged), .reconcile:
                // A timer can fire before the first power notification after sleep.
                state.powerSource = powerSource.current()
                fallthrough
            case .lifecycleEvent(.runningAppsChanged):
                reconcileRunning(&state)
                refreshRunningAppCandidates(&state)
                return scheduleResume(state)

            case let .powerSourceChanged(source):
                state.powerSource = source
                reconcileRunning(&state)
                return .none

            case let .lowBatterySleepToggled(isOn):
                state.$allowsSleepOnLowBattery.withLock { $0 = isOn }
                reconcileRunning(&state)
                return .none

            case let .pauseUntilMorningTapped(id):
                guard let morning = calendar.nextDate(
                    after: date.now,
                    matching: DateComponents(hour: Self.morningHour),
                    matchingPolicy: .nextTime
                ) else { return .none }
                state.$watchedApps.withLock { apps in
                    guard let index = apps.firstIndex(where: { $0.bundleID == id }) else { return }
                    apps[index].pause(until: morning, in: calendar.timeZone)
                }
                state.runningWatchedIDs.remove(id)
                syncAssertion(&state)
                return scheduleResume(state)

            case .runningAppCandidatesRefreshRequested:
                refreshRunningAppCandidates(&state)
                return .none

            case let .addAppRequested(app):
                guard
                    WatchedApp.canWatch(bundleID: app.bundleID),
                    !state.watchedApps.contains(where: { $0.bundleID == app.bundleID })
                else { return .none }
                state.$watchedApps.withLock { $0.append(app) }
                if lifecycle.runningBundleIDs().contains(app.bundleID) {
                    state.runningWatchedIDs.insert(app.bundleID)
                    syncAssertion(&state)
                }
                return requestReviewIfEarned(state)

            case let .removeAppRequested(id):
                state.$watchedApps.withLock { $0.removeAll { $0.bundleID == id } }
                if state.runningWatchedIDs.remove(id) != nil {
                    syncAssertion(&state)
                }
                return .none

            case let .observationToggled(id, isObserved):
                state.$watchedApps.withLock { apps in
                    guard let index = apps.firstIndex(where: { $0.bundleID == id }) else { return }
                    apps[index].setObservation(isObserved)
                }

                if isObserved {
                    if lifecycle.runningBundleIDs().contains(id) {
                        state.runningWatchedIDs.insert(id)
                    }
                } else {
                    state.runningWatchedIDs.remove(id)
                }
                syncAssertion(&state)
                return requestReviewIfEarned(state)

            case let .launchAtLoginToggled(enable):
                let previous = state.launchAtLoginStatus
                state.launchAtLoginFailed = false
                state.launchAtLoginStatus = enable ? .enabled : .disabled
                return .run { send in
                    do {
                        try launchAtLogin.setEnabled(enable)
                        let actual = launchAtLogin.status()
                        let resolved: LaunchAtLoginStatus
                        switch actual {
                        case .enabled, .disabled, .requiresApproval:
                            resolved = actual
                        case .unknown, .error:
                            resolved = enable ? .enabled : .disabled
                        }
                        await send(.launchAtLoginStatusUpdated(resolved))
                    } catch {
                        // Registering can fail only because approval is still pending.
                        let isPending = launchAtLogin.status() == .requiresApproval
                        if enable, isPending {
                            await send(.launchAtLoginStatusUpdated(.requiresApproval))
                        } else {
                            await send(.launchAtLoginChangeFailed(previous))
                        }
                    }
                }
                .cancellable(id: CancelID.launchAtLogin, cancelInFlight: true)

            case let .launchAtLoginStatusUpdated(status):
                state.launchAtLoginStatus = status
                return .none

            case let .launchAtLoginChangeFailed(previous):
                state.launchAtLoginStatus = previous
                state.launchAtLoginFailed = true
                return .none

            case .welcomeShown:
                state.$hasSeenWelcome.withLock { $0 = true }
                return .none

            case .quitTapped:
                assertion.release()
                state.assertionHeld = false
                quitter.quit()
                return .none
            }
        }
    }

    private func reconcileRunning(_ state: inout State) {
        refreshPauses(&state)
        let running = lifecycle.runningBundleIDs().intersection(observedIDs(in: state))
        let hasSameApps = running == state.runningWatchedIDs
        state.runningWatchedIDs = running
        let isInSync = hasSameApps && state.assertionHeld == state.shouldHoldAssertion
        // Every app launch and quit lands here, so leave a correct assertion alone.
        guard !isInSync else { return }
        let wasHeld = state.assertionHeld
        syncAssertion(&state)
        if wasHeld, running.isEmpty {
            state.$completedAwakeSessions.withLock { $0 += 1 }
        }
    }

    private func refreshPauses(_ state: inout State) {
        guard state.watchedApps.contains(where: { $0.pausedUntil != nil }) else { return }
        let now = date.now
        let zone = calendar.timeZone
        var apps = state.watchedApps
        for index in apps.indices {
            apps[index].refreshPause(at: now, in: zone)
        }
        if apps != state.watchedApps {
            state.$watchedApps.withLock { $0 = apps }
        }
    }

    /// Resumes the next paused app on time. After sleep, the wake event covers it.
    private func scheduleResume(_ state: State) -> Effect<Action> {
        guard let end = state.watchedApps.compactMap(\.pausedUntil).min() else {
            return .cancel(id: CancelID.resume)
        }
        let delay = max(1, end.timeIntervalSince(date.now))
        return .run { send in
            try await clock.sleep(for: .seconds(delay))
            await send(.reconcile)
        }
        .cancellable(id: CancelID.resume, cancelInFlight: true)
    }

    private func requestReviewIfEarned(_ state: State) -> Effect<Action> {
        guard state.completedAwakeSessions >= Self.sessionsBeforeReview else { return .none }
        return .run { _ in await reviewPrompt.requestIfAppropriate() }
    }

    private func observedIDs(in state: State) -> Set<String> {
        Set(state.watchedApps.filter(\.isObserved).map(\.bundleID))
    }

    private func refreshRunningAppCandidates(_ state: inout State) {
        state.runningAppCandidates = lifecycle.runningApps()
    }

    private func syncAssertion(_ state: inout State) {
        if !state.shouldHoldAssertion {
            assertion.release()
            state.assertionHeld = false
        } else {
            let names = state.activeAppNames.joined(separator: ", ")
            state.assertionHeld = assertion.acquire("Nightcap: \(names)")
        }
    }
}
