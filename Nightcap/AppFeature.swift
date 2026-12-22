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
        var runningWatchedIDs: Set<String> = []
        var runningAppCandidates: [WatchedApp] = []
        var launchAtLoginStatus: LaunchAtLoginStatus = .unknown
        var launchAtLoginFailed = false
        var assertionHeld = false

        /// People who already have a list know where Nightcap is.
        var isFirstRun: Bool { !hasSeenWelcome && watchedApps.isEmpty }

        /// A watched app is running, but macOS refused the request to stay awake.
        var assertionFailed: Bool { !runningWatchedIDs.isEmpty && !assertionHeld }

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
        case launchAtLoginToggled(Bool)
        case launchAtLoginStatusUpdated(LaunchAtLoginStatus)
        case launchAtLoginChangeFailed(LaunchAtLoginStatus)
        case welcomeShown
        case welcomeBecameActive
        case quitTapped
    }

    /// Ask for a rating only after Nightcap has done its job this many times.
    static let sessionsBeforeReview = 3

    private enum CancelID { case lifecycle, launchAtLogin }

    @Dependency(\.appLifecycleClient) var lifecycle
    @Dependency(\.powerAssertionClient) var assertion
    @Dependency(\.launchAtLoginClient) var launchAtLogin
    @Dependency(\.appQuitterClient) var quitter
    @Dependency(\.reviewPromptClient) var reviewPrompt

    var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .onAppear:
                state.launchAtLoginStatus = launchAtLogin.status()
                reconcileRunning(&state)
                refreshRunningAppCandidates(&state)
                return .run { send in
                    for await event in lifecycle.events() {
                        await send(.lifecycleEvent(event))
                    }
                }
                .cancellable(id: CancelID.lifecycle, cancelInFlight: true)

            case .lifecycleEvent(.menuOpened), .welcomeBecameActive:
                // The user can approve or remove the login item in System Settings.
                let status = launchAtLogin.status()
                if status != state.launchAtLoginStatus { state.launchAtLoginFailed = false }
                state.launchAtLoginStatus = status
                return .none

            case .lifecycleEvent, .reconcile:
                reconcileRunning(&state)
                refreshRunningAppCandidates(&state)
                return .none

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
                    apps[index].isObserved = isObserved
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
        let running = lifecycle.runningBundleIDs().intersection(observedIDs(in: state))
        let isInSync = running == state.runningWatchedIDs && state.assertionHeld == !running.isEmpty
        state.runningWatchedIDs = running
        // Every app launch and quit lands here, so leave a correct assertion alone.
        guard !isInSync else { return }
        let wasHeld = state.assertionHeld
        syncAssertion(&state)
        if wasHeld, running.isEmpty {
            state.$completedAwakeSessions.withLock { $0 += 1 }
        }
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
        if state.runningWatchedIDs.isEmpty {
            assertion.release()
            state.assertionHeld = false
        } else {
            let names = state.activeAppNames.joined(separator: ", ")
            state.assertionHeld = assertion.acquire("Nightcap: \(names)")
        }
    }
}
