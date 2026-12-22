import ComposableArchitecture
import XCTest
@testable import Nightcap

@MainActor
final class WelcomeTests: XCTestCase {
    func test_welcome_is_for_new_users_only_and_shows_once() async {
        let store = makeStore(env: makeEnv(running: []), savedApps: [])
        XCTAssertTrue(store.state.isFirstRun)

        await store.send(.welcomeShown) { $0.$hasSeenWelcome.withLock { $0 = true } }
        XCTAssertFalse(store.state.isFirstRun)
    }

    func test_people_with_a_saved_list_do_not_see_the_welcome() {
        let store = makeStore(env: makeEnv(running: []))
        XCTAssertFalse(store.state.isFirstRun)
    }

    func test_paused_app_shows_off_and_turning_it_on_resumes_it() async {
        var paused = WatchedApp.ghostty
        paused.isObserved = false
        let store = makeStore(env: makeEnv(running: [paused.bundleID]), savedApps: [paused])
        store.exhaustivity = .off
        XCTAssertEqual(WelcomeView.keepingAwakeIDs(in: store.state.watchedApps), [])

        await store.send(WelcomeView.turnOnAction(for: paused, in: store.state.watchedApps))

        XCTAssertEqual(WelcomeView.keepingAwakeIDs(in: store.state.watchedApps), [paused.bundleID])
        XCTAssertEqual(store.state.watchedApps.count, 1)
        XCTAssertTrue(store.state.assertionHeld)
    }
}
