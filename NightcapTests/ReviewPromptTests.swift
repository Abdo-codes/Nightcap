import ComposableArchitecture
import XCTest
@testable import Nightcap

@MainActor
final class ReviewPromptTests: XCTestCase {
    private let writer = WatchedApp(bundleID: "com.example.writer", displayName: "Writer")

    func test_first_added_app_does_not_ask_for_a_rating() async {
        let env = makeEnv(running: [])
        let store = makeStore(env: env)

        await store.send(.addAppRequested(writer)) {
            $0.$watchedApps.withLock { $0.append(self.writer) }
        }
        XCTAssertEqual(env.reviewPrompts.value, 0)
    }

    func test_rating_is_requested_on_an_action_after_three_completed_sessions() async {
        let env = makeEnv(running: [])
        let store = makeStore(env: env)

        for session in 1...3 {
            env.running.setValue([WatchedApp.ghostty.id])
            await store.send(.lifecycleEvent(.runningAppsChanged)) {
                $0.runningWatchedIDs = [WatchedApp.ghostty.id]
                $0.assertionHeld = true
            }
            env.running.setValue([])
            await store.send(.lifecycleEvent(.runningAppsChanged)) {
                $0.$completedAwakeSessions.withLock { $0 = session }
                $0.runningWatchedIDs = []
                $0.assertionHeld = false
            }
        }
        XCTAssertEqual(env.reviewPrompts.value, 0)

        await store.send(.addAppRequested(writer)) {
            $0.$watchedApps.withLock { $0.append(self.writer) }
        }
        await store.finish()
        XCTAssertEqual(env.reviewPrompts.value, 1)
    }

    func test_pausing_a_running_app_is_not_a_completed_session() async {
        let store = makeStore(env: makeEnv(running: [WatchedApp.ghostty.id]))
        await store.send(.onAppear) {
            $0.runningWatchedIDs = [WatchedApp.ghostty.id]
            $0.assertionHeld = true
            $0.launchAtLoginStatus = .disabled
        }
        await store.send(.observationToggled(WatchedApp.ghostty.id, false)) {
            $0.$watchedApps.withLock { $0[0].isObserved = false }
            $0.runningWatchedIDs = []
            $0.assertionHeld = false
        }
        XCTAssertEqual(store.state.completedAwakeSessions, 0)
    }
}
