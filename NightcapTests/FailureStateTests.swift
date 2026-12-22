import ComposableArchitecture
import XCTest
@testable import Nightcap

@MainActor
final class FailureStateTests: XCTestCase {
    func test_refused_assertion_is_reported_and_can_be_retried() async {
        let env = makeEnv(running: [WatchedApp.ghostty.id])
        let store = makeStore(env: env, acquireReturns: false)

        await store.send(.onAppear) {
            $0.runningWatchedIDs = [WatchedApp.ghostty.id]
            $0.launchAtLoginStatus = .disabled
        }
        XCTAssertTrue(store.state.assertionFailed)

        store.dependencies.powerAssertionClient.acquire = { _ in true }
        await store.send(.reconcile) { $0.assertionHeld = true }
        XCTAssertFalse(store.state.assertionFailed)
    }

    func test_opening_menu_refreshes_launch_at_login_status() async {
        let store = makeStore(env: makeEnv(running: []))
        await store.send(.onAppear) { $0.launchAtLoginStatus = .disabled }

        store.dependencies.launchAtLoginClient.status = { .enabled }
        await store.send(.lifecycleEvent(.menuOpened)) { $0.launchAtLoginStatus = .enabled }
    }

    func test_failure_note_stays_until_the_status_changes() async {
        let store = makeStore(env: makeEnv(running: []))
        store.dependencies.launchAtLoginClient.setEnabled = { _ in throw TestError.simulated }
        await store.send(.onAppear) { $0.launchAtLoginStatus = .disabled }
        await store.send(.launchAtLoginToggled(true)) { $0.launchAtLoginStatus = .enabled }
        await store.receive(\.launchAtLoginChangeFailed) {
            $0.launchAtLoginStatus = .disabled
            $0.launchAtLoginFailed = true
        }

        await store.send(.lifecycleEvent(.menuOpened))

        store.dependencies.launchAtLoginClient.status = { .enabled }
        await store.send(.lifecycleEvent(.menuOpened)) {
            $0.launchAtLoginStatus = .enabled
            $0.launchAtLoginFailed = false
        }
    }

    func test_registration_waiting_for_approval_is_not_a_failure() async {
        let store = makeStore(env: makeEnv(running: []))
        store.dependencies.launchAtLoginClient.setEnabled = { _ in throw TestError.simulated }
        store.dependencies.launchAtLoginClient.status = { .requiresApproval }

        await store.send(.launchAtLoginToggled(true)) { $0.launchAtLoginStatus = .enabled }
        await store.receive(\.launchAtLoginStatusUpdated) { $0.launchAtLoginStatus = .requiresApproval }
    }

    func test_finder_and_nightcap_are_refused() async {
        let env = makeEnv(running: ["com.apple.finder"])
        let store = makeStore(env: env)

        await store.send(.addAppRequested(WatchedApp(bundleID: "com.apple.finder", displayName: "Finder")))
        let own = Bundle.main.bundleIdentifier!
        await store.send(.addAppRequested(WatchedApp(bundleID: own, displayName: "Nightcap")))
        XCTAssertTrue(env.acquired.value.isEmpty)
    }

    func test_removing_one_of_two_running_apps_keeps_the_mac_awake() async {
        let zoom = WatchedApp(bundleID: "us.zoom.xos", displayName: "Zoom")
        let env = makeEnv(running: [WatchedApp.ghostty.id, zoom.id])
        let store = makeStore(env: env, savedApps: [.ghostty, zoom])

        await store.send(.onAppear) {
            $0.runningWatchedIDs = [WatchedApp.ghostty.id, zoom.id]
            $0.assertionHeld = true
            $0.launchAtLoginStatus = .disabled
        }
        await store.send(.removeAppRequested(zoom.id)) {
            $0.$watchedApps.withLock { $0.removeLast() }
            $0.runningWatchedIDs = [WatchedApp.ghostty.id]
        }
        XCTAssertEqual(env.released.value, 0)
        XCTAssertEqual(env.acquired.value.last, "Nightcap: Ghostty")
    }
}
