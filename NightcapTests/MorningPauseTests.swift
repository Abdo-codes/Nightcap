import ComposableArchitecture
import XCTest
@testable import Nightcap

@MainActor
final class MorningPauseTests: XCTestCase {
    private let id = WatchedApp.ghostty.id

    private func calendar(_ zone: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: zone))
        return calendar
    }

    private func savedEveningPause() async throws -> [WatchedApp] {
        let store = makeStore(env: makeEnv(running: [id]))
        store.dependencies.calendar = try calendar("Europe/Amsterdam")
        store.dependencies.date = .constant(try Date("2026-12-22T23:00:00+01:00", strategy: .iso8601))
        store.dependencies.continuousClock = TestClock()
        store.exhaustivity = .off
        let timer = await store.send(.pauseUntilMorningTapped(id))
        let data = try JSONEncoder().encode(store.state.watchedApps)
        await timer.cancel()
        return try JSONDecoder().decode([WatchedApp].self, from: data)
    }

    func test_relaunch_east_of_original_zone_after_local_six_resumes_immediately() async throws {
        let apps = try await savedEveningPause()
        let store = makeStore(env: makeEnv(running: [id]), savedApps: apps)
        store.dependencies.calendar = try calendar("Europe/Helsinki")
        store.dependencies.date = .constant(try Date("2026-12-23T06:15:00+02:00", strategy: .iso8601))
        store.dependencies.continuousClock = TestClock()
        let task = await store.send(.onAppear) {
            $0.launchAtLoginStatus = .disabled
            $0.$watchedApps.withLock { $0 = [.ghostty] }
            $0.runningWatchedIDs = [self.id]
            $0.assertionHeld = true
        }
        await task.cancel()
    }

    func test_wake_west_of_original_zone_waits_for_local_six() async throws {
        let apps = try await savedEveningPause()
        let clock = TestClock()
        let wake = try Date("2026-12-23T05:30:00Z", strategy: .iso8601)
        let now = LockIsolated(wake)
        let env = makeEnv(running: [id])
        let store = makeStore(env: env, savedApps: apps)
        store.dependencies.calendar = try calendar("Europe/London")
        store.dependencies.date = DateGenerator { now.value }
        store.dependencies.continuousClock = clock
        let six = now.value.addingTimeInterval(1800)
        await store.send(.lifecycleEvent(.wake)) {
            $0.$watchedApps.withLock { $0[0].pausedUntil = six }
        }
        XCTAssertTrue(env.acquired.value.isEmpty)
        now.setValue(six)
        await clock.advance(by: .seconds(1800))
        await store.receive(\.reconcile) {
            $0.$watchedApps.withLock { $0 = [.ghostty] }
            $0.runningWatchedIDs = [self.id]
            $0.assertionHeld = true
        }
    }

    func test_clock_jump_past_six_resumes_without_waiting_for_the_old_timer() async throws {
        let apps = try await savedEveningPause()
        let store = makeStore(env: makeEnv(running: [id]), savedApps: apps)
        store.dependencies.calendar = try calendar("Europe/Amsterdam")
        store.dependencies.continuousClock = TestClock()
        store.dependencies.date = .constant(try Date("2026-12-23T05:30:00+01:00", strategy: .iso8601))
        await store.send(.onAppear) { $0.launchAtLoginStatus = .disabled }

        store.dependencies.date = .constant(try Date("2026-12-23T06:05:00+01:00", strategy: .iso8601))
        await store.send(.lifecycleEvent(.timeChanged)) {
            $0.$watchedApps.withLock { $0 = [.ghostty] }
            $0.runningWatchedIDs = [self.id]
            $0.assertionHeld = true
        }
        await store.finish()
    }

    func test_clock_rollback_replaces_the_timer_without_resuming_early() async throws {
        let apps = try await savedEveningPause()
        let store = makeStore(env: makeEnv(running: [id]), savedApps: apps)
        let clock = TestClock()
        let start = try Date("2026-12-23T05:30:00+01:00", strategy: .iso8601)
        let now = LockIsolated(start)
        store.dependencies.calendar = try calendar("Europe/Amsterdam")
        store.dependencies.continuousClock = clock
        store.dependencies.date = DateGenerator { now.value }
        await store.send(.onAppear) { $0.launchAtLoginStatus = .disabled }
        now.setValue(start.addingTimeInterval(-3600))
        await store.send(.lifecycleEvent(.timeChanged))
        now.setValue(start)
        await clock.advance(by: .seconds(3600))
        XCTAssertFalse(store.state.assertionHeld)
        now.setValue(start.addingTimeInterval(1800))
        await clock.advance(by: .seconds(1800))
        await store.receive(\.reconcile) {
            $0.$watchedApps.withLock { $0 = [.ghostty] }
            $0.runningWatchedIDs = [self.id]
            $0.assertionHeld = true
        }
        await store.finish()
    }

    func test_manual_resume_clears_the_saved_morning_before_an_indefinite_pause() async throws {
        let apps = try await savedEveningPause()
        let store = makeStore(env: makeEnv(running: [id]), savedApps: apps)
        await store.send(.observationToggled(id, true)) {
            $0.$watchedApps.withLock { $0 = [.ghostty] }
            $0.runningWatchedIDs = [self.id]
            $0.assertionHeld = true
        }
        await store.send(.observationToggled(id, false)) {
            $0.$watchedApps.withLock { $0[0].isObserved = false }
            $0.runningWatchedIDs = []
            $0.assertionHeld = false
        }
        await store.send(.lifecycleEvent(.timeChanged))
        XCTAssertFalse(store.state.assertionHeld)
    }

    func test_spring_and_autumn_transitions_both_resume_at_six() async throws {
        let zone = try calendar("Europe/Amsterdam")
        for (start, end) in [
            ("2026-03-28T23:00:00+01:00", "2026-03-29T06:00:00+02:00"),
            ("2026-10-24T23:00:00+02:00", "2026-10-25T06:00:00+01:00")
        ] {
            let evening = try Date(start, strategy: .iso8601)
            let morning = try Date(end, strategy: .iso8601)
            let clock = TestClock()
            let now = LockIsolated(evening)
            let store = makeStore(env: makeEnv(running: [id]))
            store.dependencies.calendar = zone
            store.dependencies.date = DateGenerator { now.value }
            store.dependencies.continuousClock = clock
            await store.send(.pauseUntilMorningTapped(id)) {
                $0.$watchedApps.withLock { $0[0].pause(until: morning, in: zone.timeZone) }
            }
            now.setValue(morning)
            await clock.advance(by: .seconds(morning.timeIntervalSince(evening)))
            await store.receive(\.reconcile) {
                $0.$watchedApps.withLock { $0 = [.ghostty] }
                $0.runningWatchedIDs = [self.id]
                $0.assertionHeld = true
            }
        }
    }

    func test_clock_and_time_zone_notifications_reach_the_lifecycle_stream() async {
        let events = AppLifecycleClient.liveValue.events()
        let received = expectation(description: "Both system time changes are observed")
        received.expectedFulfillmentCount = 2
        let task = Task {
            for await event in events where event == .timeChanged {
                received.fulfill()
            }
        }
        defer { task.cancel() }
        NotificationCenter.default.post(name: .NSSystemClockDidChange, object: nil)
        NotificationCenter.default.post(name: .NSSystemTimeZoneDidChange, object: nil)
        await fulfillment(of: [received], timeout: 2)
    }
}
