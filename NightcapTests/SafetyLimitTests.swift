import ComposableArchitecture
import XCTest
@testable import Nightcap

@MainActor
final class SafetyLimitTests: XCTestCase {
    private let id = WatchedApp.ghostty.id
    private let low = PowerSource(hasBattery: true, isOnBattery: true, percent: 19)

    private func makeRunningStore(_ env: TestEnv) async -> TestStore<AppFeature.State, AppFeature.Action> {
        let store = makeStore(env: env)
        await store.send(.onAppear) {
            $0.runningWatchedIDs = [self.id]
            $0.assertionHeld = true
            $0.launchAtLoginStatus = .disabled
        }
        return store
    }

    func test_low_battery_changes_nothing_until_the_user_turns_the_limit_on() async {
        let env = makeEnv(running: [id])
        let store = await makeRunningStore(env)

        await store.send(.powerSourceChanged(low)) { $0.powerSource = self.low }
        XCTAssertEqual(env.released.value, 0)

        await store.send(.lowBatterySleepToggled(true)) {
            $0.$allowsSleepOnLowBattery.withLock { $0 = true }
            $0.assertionHeld = false
        }
        XCTAssertTrue(store.state.isReleasedForBattery)
        XCTAssertFalse(store.state.assertionFailed)
    }

    func test_plugging_in_keeps_the_mac_awake_again() async {
        let store = await makeRunningStore(makeEnv(running: [id]))
        await store.send(.lowBatterySleepToggled(true)) {
            $0.$allowsSleepOnLowBattery.withLock { $0 = true }
        }
        await store.send(.powerSourceChanged(low)) {
            $0.powerSource = self.low
            $0.assertionHeld = false
        }
        await store.send(.lifecycleEvent(.runningAppsChanged))

        let charging = PowerSource(hasBattery: true, isOnBattery: false, percent: 19)
        await store.send(.powerSourceChanged(charging)) {
            $0.powerSource = charging
            $0.assertionHeld = true
        }
    }

    func test_twenty_percent_is_not_low() {
        XCTAssertFalse(PowerSource(hasBattery: true, isOnBattery: true, percent: 20).isLow)
        XCTAssertFalse(PowerSource(hasBattery: true, isOnBattery: false, percent: 5).isLow)
    }

    func test_wake_checks_battery_even_when_the_power_notification_was_missed() async {
        let env = makeEnv(running: [id])
        let store = await makeRunningStore(env)
        await store.send(.lowBatterySleepToggled(true)) {
            $0.$allowsSleepOnLowBattery.withLock { $0 = true }
        }

        let battery = LockIsolated(low)
        store.dependencies.powerSourceClient.current = { battery.value }
        await store.send(.lifecycleEvent(.wake)) {
            $0.powerSource = self.low
            $0.assertionHeld = false
        }
        XCTAssertEqual(env.released.value, 1)
        XCTAssertTrue(store.state.isReleasedForBattery)

        let pluggedIn = PowerSource(hasBattery: true, isOnBattery: false, percent: 18)
        battery.setValue(pluggedIn)
        await store.send(.lifecycleEvent(.wake)) {
            $0.powerSource = pluggedIn
            $0.assertionHeld = true
        }
        await store.send(.lifecycleEvent(.wake))
        XCTAssertEqual(env.acquired.value.count, 2)
    }

    func test_morning_wake_on_low_battery_resumes_watching_without_acquiring() async {
        let now = Date(timeIntervalSince1970: 1_000_000)
        var paused = WatchedApp.ghostty
        paused.isObserved = false
        paused.pausedUntil = now
        let env = makeEnv(running: [id])
        let store = makeStore(env: env, savedApps: [paused])
        store.dependencies.calendar = Calendar(identifier: .gregorian)
        store.dependencies.date = .constant(now.addingTimeInterval(-60))
        await store.send(.lowBatterySleepToggled(true)) {
            $0.$allowsSleepOnLowBattery.withLock { $0 = true }
        }
        store.dependencies.date = .constant(now)
        store.dependencies.powerSourceClient.current = { [low] in low }
        await store.send(.lifecycleEvent(.wake)) {
            $0.powerSource = self.low
            $0.$watchedApps.withLock { $0[0] = .ghostty }
            $0.runningWatchedIDs = [self.id]
        }
        XCTAssertTrue(env.acquired.value.isEmpty)
    }

    func test_pause_until_morning_resumes_by_itself() async throws {
        let clock = TestClock()
        let store = await makeRunningStore(makeEnv(running: [id]))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Amsterdam"))
        let evening = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 22, hour: 23)))
        let morning = evening.addingTimeInterval(7 * 3600)
        let now = LockIsolated(evening)
        store.dependencies.calendar = calendar
        store.dependencies.continuousClock = clock
        store.dependencies.date = DateGenerator { now.value }

        await store.send(.pauseUntilMorningTapped(id)) {
            $0.$watchedApps.withLock {
                $0[0].pause(until: morning, in: calendar.timeZone)
            }
            $0.runningWatchedIDs = []
            $0.assertionHeld = false
        }

        now.setValue(morning)
        await clock.advance(by: .seconds(7 * 3600))
        await store.receive(\.reconcile) {
            $0.$watchedApps.withLock {
                $0[0] = .ghostty
            }
            $0.runningWatchedIDs = [self.id]
            $0.assertionHeld = true
        }
    }

    func test_pause_that_ended_while_asleep_resumes_on_wake() async {
        let now = Date(timeIntervalSince1970: 1_000_000)
        var paused = WatchedApp(bundleID: id, displayName: "Ghostty", isObserved: false)
        paused.pausedUntil = now.addingTimeInterval(-60)
        let store = makeStore(env: makeEnv(running: [id]), savedApps: [paused])
        store.dependencies.calendar = Calendar(identifier: .gregorian)
        store.dependencies.date = .constant(now)

        await store.send(.lifecycleEvent(.wake)) {
            $0.$watchedApps.withLock { $0[0] = .ghostty }
            $0.runningWatchedIDs = [self.id]
            $0.assertionHeld = true
        }
    }
}
