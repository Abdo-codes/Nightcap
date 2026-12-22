import ComposableArchitecture
import ConcurrencyExtras
import Foundation
@testable import Nightcap

enum TestError: Error { case simulated }

struct TestEnv {
    let running: LockIsolated<Set<String>>
    let runningApps: LockIsolated<[WatchedApp]>
    let acquired: LockIsolated<[String]>
    let released: LockIsolated<Int>
    let reviewPrompts: LockIsolated<Int>
}

func makeEnv(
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

@MainActor
func makeStore(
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

extension WatchedApp {
    static let ghostty = WatchedApp(
        bundleID: "com.mitchellh.ghostty",
        displayName: "Ghostty"
    )
}
