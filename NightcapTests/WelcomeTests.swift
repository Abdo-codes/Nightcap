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
}
