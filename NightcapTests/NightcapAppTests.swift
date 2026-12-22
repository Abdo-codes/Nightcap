import ComposableArchitecture
import ConcurrencyExtras
import Foundation
import XCTest
@testable import Nightcap

@MainActor
final class NightcapAppTests: XCTestCase {
    func test_new_list_allows_sleep_until_the_user_chooses_a_running_app() async {
        let app = WatchedApp.ghostty
        let env = makeEnv(running: [app.id], runningApps: [app])
        let store = makeStore(env: env, savedApps: nil)
        XCTAssertTrue(store.state.watchedApps.isEmpty)

        await store.send(.onAppear) {
            $0.runningAppCandidates = [app]
            $0.launchAtLoginStatus = .disabled
        }
        await store.send(.lifecycleEvent(.wake))
        XCTAssertTrue(env.acquired.value.isEmpty)

        await store.send(.addAppRequested(app)) {
            $0.$watchedApps.withLock { $0.append(app) }
            $0.runningWatchedIDs = [app.id]
            $0.assertionHeld = true
        }
        await store.send(.removeAppRequested(app.id)) {
            $0.$watchedApps.withLock { $0.removeAll() }
            $0.runningWatchedIDs = []
            $0.assertionHeld = false
        }
        await store.send(.reconcile)
        XCTAssertEqual(env.acquired.value, ["Nightcap: Ghostty"])
    }

    func test_watched_app_joining_running_list_triggers_acquire() async {
        let env = makeEnv(running: [])
        let store = makeStore(env: env)

        await store.send(.onAppear) {
            $0.launchAtLoginStatus = .disabled
        }

        env.running.setValue(["com.mitchellh.ghostty"])
        await store.send(.lifecycleEvent(.runningAppsChanged)) {
            $0.runningWatchedIDs = ["com.mitchellh.ghostty"]
            $0.assertionHeld = true
        }

        XCTAssertEqual(env.acquired.value, ["Nightcap: Ghostty"])
    }

    func test_watched_app_leaving_running_list_releases() async {
        let env = makeEnv(running: ["com.mitchellh.ghostty"])
        let store = makeStore(env: env)

        await store.send(.onAppear) {
            $0.runningWatchedIDs = ["com.mitchellh.ghostty"]
            $0.assertionHeld = true
            $0.launchAtLoginStatus = .disabled
        }

        env.running.setValue([])
        await store.send(.lifecycleEvent(.runningAppsChanged)) {
            $0.runningWatchedIDs = []
            $0.assertionHeld = false
        }

        XCTAssertGreaterThanOrEqual(env.released.value, 1)
    }

    func test_unrelated_change_leaves_held_assertion_untouched() async {
        let env = makeEnv(running: ["com.mitchellh.ghostty"])
        let store = makeStore(env: env)

        await store.send(.onAppear) {
            $0.runningWatchedIDs = ["com.mitchellh.ghostty"]
            $0.assertionHeld = true
            $0.launchAtLoginStatus = .disabled
        }

        await store.send(.lifecycleEvent(.runningAppsChanged))
        XCTAssertEqual(env.acquired.value, ["Nightcap: Ghostty"])
        XCTAssertEqual(env.released.value, 0)
    }

    func test_wake_event_reconciles_running_apps() async {
        let env = makeEnv(running: [])
        let store = makeStore(env: env)

        await store.send(.onAppear) {
            $0.launchAtLoginStatus = .disabled
        }

        env.running.setValue(["com.mitchellh.ghostty"])
        await store.send(.lifecycleEvent(.wake)) {
            $0.runningWatchedIDs = ["com.mitchellh.ghostty"]
            $0.assertionHeld = true
        }

        env.running.setValue([])
        await store.send(.lifecycleEvent(.wake)) {
            $0.runningWatchedIDs = []
            $0.assertionHeld = false
        }
    }

    func test_on_appear_loads_running_app_candidates() async {
        let xcode = WatchedApp(bundleID: "com.apple.dt.Xcode", displayName: "Xcode")
        let zoom = WatchedApp(bundleID: "us.zoom.xos", displayName: "zoom.us")
        let env = makeEnv(running: [], runningApps: [xcode, zoom])
        let store = makeStore(env: env)

        await store.send(.onAppear) {
            $0.launchAtLoginStatus = .disabled
            $0.runningAppCandidates = [xcode, zoom]
        }
    }

    func test_launch_event_for_unwatched_app_refreshes_running_app_candidates() async {
        let xcode = WatchedApp(bundleID: "com.apple.dt.Xcode", displayName: "Xcode")
        let env = makeEnv(running: [], runningApps: [])
        let store = makeStore(env: env)

        await store.send(.onAppear) {
            $0.launchAtLoginStatus = .disabled
        }

        env.runningApps.setValue([xcode])
        await store.send(.lifecycleEvent(.runningAppsChanged)) {
            $0.runningAppCandidates = [xcode]
        }
    }

    func test_adding_running_app_uses_existing_watch_flow() async {
        let xcode = WatchedApp(bundleID: "com.apple.dt.Xcode", displayName: "Xcode")
        let env = makeEnv(running: [xcode.bundleID], runningApps: [xcode])
        let store = makeStore(env: env)

        await store.send(.onAppear) {
            $0.runningAppCandidates = [xcode]
            $0.launchAtLoginStatus = .disabled
        }

        await store.send(.addAppRequested(xcode)) {
            $0.$watchedApps.withLock { $0.append(xcode) }
            $0.runningWatchedIDs = [xcode.bundleID]
            $0.assertionHeld = true
        }

        XCTAssertEqual(env.acquired.value, ["Nightcap: Xcode"])
    }

    func test_duplicate_add_is_a_no_op() async {
        let env = makeEnv(running: [])
        let store = makeStore(env: env)

        await store.send(.onAppear) {
            $0.launchAtLoginStatus = .disabled
        }

        let duplicate = WatchedApp(bundleID: "com.mitchellh.ghostty", displayName: "Ghostty")
        await store.send(.addAppRequested(duplicate))
        XCTAssertEqual(env.reviewPrompts.value, 0)
    }

    func test_add_new_app_requests_review_after_value_moment() async {
        let env = makeEnv(running: [])
        let store = makeStore(env: env)

        await store.send(.onAppear) {
            $0.launchAtLoginStatus = .disabled
        }

        let app = WatchedApp(bundleID: "com.example.writer", displayName: "Writer")
        await store.send(.addAppRequested(app)) {
            $0.$watchedApps.withLock { $0.append(app) }
        }

        XCTAssertEqual(env.reviewPrompts.value, 1)
    }

    func test_observation_toggle_off_releases_running_app_without_removing_it() async {
        let env = makeEnv(running: ["com.mitchellh.ghostty"])
        let store = makeStore(env: env)

        await store.send(.onAppear) {
            $0.runningWatchedIDs = ["com.mitchellh.ghostty"]
            $0.assertionHeld = true
            $0.launchAtLoginStatus = .disabled
        }

        await store.send(.observationToggled("com.mitchellh.ghostty", false)) {
            $0.$watchedApps.withLock { $0[0].isObserved = false }
            $0.runningWatchedIDs = []
            $0.assertionHeld = false
        }

        XCTAssertGreaterThanOrEqual(env.released.value, 1)
    }

    func test_observation_toggle_on_acquires_if_app_is_running() async {
        let env = makeEnv(running: ["com.mitchellh.ghostty"])
        let store = makeStore(env: env)

        await store.send(.onAppear) {
            $0.runningWatchedIDs = ["com.mitchellh.ghostty"]
            $0.assertionHeld = true
            $0.launchAtLoginStatus = .disabled
        }

        await store.send(.observationToggled("com.mitchellh.ghostty", false)) {
            $0.$watchedApps.withLock { $0[0].isObserved = false }
            $0.runningWatchedIDs = []
            $0.assertionHeld = false
        }

        await store.send(.observationToggled("com.mitchellh.ghostty", true)) {
            $0.$watchedApps.withLock { $0[0].isObserved = true }
            $0.runningWatchedIDs = ["com.mitchellh.ghostty"]
            $0.assertionHeld = true
        }

        XCTAssertEqual(env.acquired.value, ["Nightcap: Ghostty", "Nightcap: Ghostty"])
    }

    func test_unobserved_app_launch_does_not_acquire() async {
        let env = makeEnv(running: [])
        let store = makeStore(env: env)

        await store.send(.onAppear) {
            $0.launchAtLoginStatus = .disabled
        }

        await store.send(.observationToggled("com.mitchellh.ghostty", false)) {
            $0.$watchedApps.withLock { $0[0].isObserved = false }
        }

        env.running.setValue(["com.mitchellh.ghostty"])
        await store.send(.lifecycleEvent(.runningAppsChanged))
        XCTAssertEqual(env.acquired.value, [])
    }

    func test_legacy_watched_app_records_decode_as_observed() throws {
        let data = #"{"bundleID":"com.example.app","displayName":"Example"}"#
            .data(using: .utf8)!

        let app = try JSONDecoder().decode(WatchedApp.self, from: data)

        XCTAssertTrue(app.isObserved)
    }

    func test_launch_at_login_failure_rolls_back() async {
        let store = TestStore(initialState: AppFeature.State()) {
            AppFeature()
        } withDependencies: {
            $0.appLifecycleClient.runningBundleIDs = { [] }
            $0.appLifecycleClient.runningApps = { [] }
            $0.appLifecycleClient.events = { .finished }
            $0.launchAtLoginClient.status = { .disabled }
            $0.launchAtLoginClient.setEnabled = { _ in throw TestError.simulated }
            $0.powerAssertionClient.acquire = { _ in true }
            $0.powerAssertionClient.release = {}
        }

        await store.send(.onAppear) {
            $0.launchAtLoginStatus = .disabled
        }

        await store.send(.launchAtLoginToggled(true)) {
            $0.launchAtLoginStatus = .enabled
        }

        await store.receive(\.launchAtLoginStatusUpdated) {
            $0.launchAtLoginStatus = .disabled
        }
    }

    func test_quit_releases_assertion_before_terminate() async {
        let env = makeEnv(running: [])
        let store = makeStore(env: env)

        await store.send(.onAppear) { $0.launchAtLoginStatus = .disabled }
        await store.send(.quitTapped)
        XCTAssertGreaterThanOrEqual(env.released.value, 1)
    }

    // MARK: - Helpers

    private enum TestError: Error { case simulated }

    private struct TestEnv {
        let running: LockIsolated<Set<String>>
        let runningApps: LockIsolated<[WatchedApp]>
        let acquired: LockIsolated<[String]>
        let released: LockIsolated<Int>
        let reviewPrompts: LockIsolated<Int>
    }

    private func makeEnv(
        running: Set<String>,
        runningApps: [WatchedApp] = []
    ) -> TestEnv {
        TestEnv(
            running: LockIsolated(running),
            runningApps: LockIsolated(runningApps),
            acquired: LockIsolated([]),
            released: LockIsolated(0),
            reviewPrompts: LockIsolated(0)
        )
    }

    private func makeStore(
        env: TestEnv,
        savedApps: [WatchedApp]? = [.ghostty],
        acquireReturns: Bool = true
    ) -> TestStore<AppFeature.State, AppFeature.Action> {
        TestStore(initialState: {
            var state = AppFeature.State()
            if let savedApps {
                state.$watchedApps = Shared(value: savedApps)
            }
            return state
        }()) {
            AppFeature()
        } withDependencies: {
            $0.appLifecycleClient.runningBundleIDs = { env.running.value }
            $0.appLifecycleClient.runningApps = { env.runningApps.value }
            $0.appLifecycleClient.events = { .finished }
            $0.launchAtLoginClient.status = { .disabled }
            $0.powerAssertionClient.acquire = { reason in
                env.acquired.withValue { $0.append(reason) }
                return acquireReturns
            }
            $0.powerAssertionClient.release = {
                env.released.withValue { $0 += 1 }
            }
            $0.reviewPromptClient.requestIfAppropriate = {
                env.reviewPrompts.withValue { $0 += 1 }
            }
        }
    }
}

private extension WatchedApp {
    static let ghostty = WatchedApp(
        bundleID: "com.mitchellh.ghostty",
        displayName: "Ghostty"
    )
}
