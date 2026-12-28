import AppKit
import Dependencies
import DependenciesMacros

@DependencyClient
struct AppLifecycleClient: Sendable {
    var runningBundleIDs: @Sendable () -> Set<String> = { [] }
    var runningApps: @Sendable () -> [WatchedApp] = { [] }
    var events: @Sendable () -> AsyncStream<Event> = { .finished }

    enum Event: Sendable, Equatable {
        case runningAppsChanged
        case wake
        case timeChanged
        case menuOpened
    }
}

extension AppLifecycleClient: DependencyKey {
    static let liveValue: AppLifecycleClient = .init(
        runningBundleIDs: {
            Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        },
        runningApps: {
            let apps = NSWorkspace.shared.runningApplications.compactMap { app -> WatchedApp? in
                guard
                    app.activationPolicy == .regular,
                    let bundleID = app.bundleIdentifier,
                    WatchedApp.canWatch(bundleID: bundleID),
                    let displayName = app.localizedName?.trimmingCharacters(in: .whitespacesAndNewlines),
                    !displayName.isEmpty
                else { return nil }

                return WatchedApp(bundleID: bundleID, displayName: displayName)
            }

            return Dictionary(grouping: apps, by: \.bundleID)
                .compactMap { $0.value.first }
                .sorted {
                    $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
                }
        },
        events: {
            AsyncStream { continuation in
                let center = NSWorkspace.shared.notificationCenter
                // macOS posts no launch or quit notification for apps without a Dock icon,
                // so watch the running list itself. `.initial` covers changes made before
                // this subscription started.
                let runningAppsObservation = NSWorkspace.shared.observe(
                    \.runningApplications,
                    options: [.initial]
                ) { _, _ in
                    continuation.yield(.runningAppsChanged)
                }
                // An app can join the list before its name and Dock status are ready.
                // This later notification refreshes the Add Running App menu.
                let launchToken = center.addObserver(
                    forName: NSWorkspace.didLaunchApplicationNotification,
                    object: nil,
                    queue: .main
                ) { _ in
                    continuation.yield(.runningAppsChanged)
                }
                let wakeToken = center.addObserver(
                    forName: NSWorkspace.didWakeNotification,
                    object: nil,
                    queue: .main
                ) { _ in
                    continuation.yield(.wake)
                }
                let menuToken = NotificationCenter.default.addObserver(
                    forName: NSMenu.didBeginTrackingNotification,
                    object: nil,
                    queue: .main
                ) { _ in
                    continuation.yield(.menuOpened)
                }
                let timeNotifications: [Notification.Name] = [.NSSystemClockDidChange, .NSSystemTimeZoneDidChange]
                let timeTokens = timeNotifications.map { name in
                    NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                        continuation.yield(.timeChanged)
                    }
                }
                continuation.onTermination = { _ in
                    runningAppsObservation.invalidate()
                    center.removeObserver(launchToken)
                    center.removeObserver(wakeToken)
                    NotificationCenter.default.removeObserver(menuToken)
                    for token in timeTokens { NotificationCenter.default.removeObserver(token) }
                }
            }
        }
    )

    static let testValue = AppLifecycleClient()
}

extension DependencyValues {
    var appLifecycleClient: AppLifecycleClient {
        get { self[AppLifecycleClient.self] }
        set { self[AppLifecycleClient.self] = newValue }
    }
}
