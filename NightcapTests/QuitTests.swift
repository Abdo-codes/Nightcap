import ComposableArchitecture
import Sharing
import XCTest
@testable import Nightcap

@MainActor
final class QuitTests: XCTestCase {
    private func watchList(at url: URL) -> Shared<[WatchedApp]> {
        withDependencies {
            $0.defaultFileStorage = .fileSystem
        } operation: {
            Shared(wrappedValue: [WatchedApp](), WatchedAppsKey(url))
        }
    }

    func test_quit_persists_a_removal_immediately_after_adding_the_same_app() async throws {
        let url = URL.temporaryDirectory.appending(component: UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        let apps = watchList(at: url)
        let savedAtQuit = LockIsolated<Data?>(nil)
        let store = TestStore(initialState: {
            let state = AppFeature.State()
            state.$watchedApps = apps
            return state
        }()) {
            AppFeature()
        } withDependencies: {
            $0.appLifecycleClient.runningBundleIDs = { [] }
            $0.appQuitterClient.quit = { savedAtQuit.setValue(try? Data(contentsOf: url)) }
            $0.powerAssertionClient.release = {}
        }

        await store.send(.addAppRequested(.ghostty)) {
            $0.$watchedApps.withLock { $0 = [.ghostty] }
        }
        await store.send(.removeAppRequested(WatchedApp.ghostty.id)) {
            $0.$watchedApps.withLock { $0 = [] }
        }
        await store.send(.quitTapped)
        await store.finish()

        let data = try XCTUnwrap(savedAtQuit.value)
        XCTAssertEqual(try JSONDecoder().decode([WatchedApp].self, from: data), [])
    }

    func test_a_rapid_add_and_pause_preserves_legacy_apps_and_the_deadline_on_disk() throws {
        let url = URL.temporaryDirectory.appending(component: UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: url) }
        let legacy = #"[{"bundleID":"com.example.writer","displayName":"Writer"}]"#
        try Data(legacy.utf8).write(to: url)
        let apps = watchList(at: url)
        let writer = WatchedApp(bundleID: "com.example.writer", displayName: "Writer")
        XCTAssertEqual(apps.wrappedValue, [writer])

        let morning = try Date("2026-12-23T06:00:00Z", strategy: .iso8601)
        apps.withLock { $0.append(.ghostty) }
        try apps.withLock { list in
            let index = try XCTUnwrap(list.firstIndex(of: .ghostty))
            list[index].pause(until: morning, in: .gmt)
        }

        let data = try Data(contentsOf: url)
        let saved = try JSONDecoder().decode([WatchedApp].self, from: data)
        XCTAssertEqual(saved.first, writer)
        XCTAssertEqual(saved.last?.pausedUntil, morning)
        XCTAssertEqual(saved.last?.isObserved, false)
        XCTAssertEqual(saved, apps.wrappedValue)
    }

    func test_quit_releases_an_active_hold_before_requesting_termination() async {
        let env = makeEnv(running: [WatchedApp.ghostty.id])
        let store = makeStore(env: env)
        let releasesAtQuit = LockIsolated<Int?>(nil)
        store.dependencies.appQuitterClient.quit = { releasesAtQuit.setValue(env.released.value) }
        await store.send(.onAppear) {
            $0.launchAtLoginStatus = .disabled
            $0.runningWatchedIDs = [WatchedApp.ghostty.id]
            $0.assertionHeld = true
        }
        await store.send(.quitTapped) { $0.assertionHeld = false }
        await store.finish()
        XCTAssertEqual(releasesAtQuit.value, 1)
    }
}
