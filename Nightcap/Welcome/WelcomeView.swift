import ComposableArchitecture
import SwiftUI

struct WelcomeView: View {
    let store: StoreOf<AppFeature>
    let onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            VStack(alignment: .leading, spacing: 8) {
                Text("Keep my Mac awake while these run")
                    .font(.headline)
                WelcomeAppList(
                    apps: listedApps,
                    watchedBundleIDs: Self.keepingAwakeIDs(in: store.watchedApps),
                    onAdd: { store.send(Self.turnOnAction(for: $0, in: store.watchedApps)) },
                    onRemove: { store.send(.removeAppRequested($0.id)) }
                )
                Text("Using a command-line agent? Choose the terminal it runs in.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            launchAtLogin

            HStack {
                Button("Other App…") {
                    MenuAppPicker.present(existingApps: store.watchedApps) {
                        store.send(.addAppRequested($0))
                    }
                }
                Spacer()
                Button("Done", action: onDone)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 420)
    }

    /// Open apps, plus any added through Other App… that are not in that list.
    private var listedApps: [WatchedApp] {
        let openIDs = Set(store.runningAppCandidates.map(\.bundleID))
        return store.runningAppCandidates + store.watchedApps.filter { !openIDs.contains($0.bundleID) }
    }

    /// Paused apps are on the list but don't keep the Mac awake, so they show as off.
    static func keepingAwakeIDs(in watchedApps: [WatchedApp]) -> Set<String> {
        Set(watchedApps.filter(\.isObserved).map(\.bundleID))
    }

    /// A paused app is already on the list, so turning it on resumes it.
    static func turnOnAction(for app: WatchedApp, in watchedApps: [WatchedApp]) -> AppFeature.Action {
        watchedApps.contains { $0.bundleID == app.bundleID }
            ? .observationToggled(app.id, true)
            : .addAppRequested(app)
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: "cup.and.saucer.fill")
                .font(.system(size: 30))
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Nightcap is in your menu bar")
                    .font(.title2.bold())
                Text("Look for the cup at the top of your screen. It fills while your Mac is kept awake. Closing the lid still puts it to sleep.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var launchAtLogin: some View {
        Toggle(
            "Open Nightcap when I log in",
            isOn: Binding(
                get: { store.launchAtLoginStatus.isOn },
                set: { store.send(.launchAtLoginToggled($0)) }
            )
        )
        if case .requiresApproval = store.launchAtLoginStatus {
            Text("Turn on Nightcap in System Settings, under Login Items, to finish.")
                .font(.callout)
                .foregroundStyle(.secondary)
        } else if store.launchAtLoginFailed {
            Text("Couldn't change this setting. Try again.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }
}
