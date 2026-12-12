import SwiftUI

struct WatchedAppsMenuSection: View {
    let watchedApps: [WatchedApp]
    let runningWatchedIDs: Set<String>
    let onObservationToggle: (WatchedApp.ID, Bool) -> Void
    let onRemove: (WatchedApp.ID) -> Void

    var body: some View {
        if watchedApps.isEmpty {
            Text("Keep your Mac awake while a chosen app runs.")
                .foregroundStyle(.secondary)
        } else {
            ForEach(watchedApps) { app in
                WatchedAppMenu(
                    app: app,
                    isRunning: runningWatchedIDs.contains(app.bundleID),
                    onObservationToggle: { isObserved in
                        onObservationToggle(app.id, isObserved)
                    },
                    onRemove: {
                        onRemove(app.id)
                    }
                )
            }
        }
    }
}

private struct WatchedAppMenu: View {
    let app: WatchedApp
    let isRunning: Bool
    let onObservationToggle: (Bool) -> Void
    let onRemove: () -> Void

    var body: some View {
        Menu {
            Button(app.isObserved ? "Pause Watching" : "Resume Watching") {
                onObservationToggle(!app.isObserved)
            }

            Button("Remove from List", role: .destructive) {
                onRemove()
            }
        } label: {
            WatchedAppMenuLabel(
                app: app,
                status: WatchedAppMenuStatus(isObserved: app.isObserved, isRunning: isRunning)
            )
        }
    }
}

private struct WatchedAppMenuLabel: View {
    let app: WatchedApp
    let status: WatchedAppMenuStatus

    var body: some View {
        HStack {
            Image(systemName: status.iconName)
                .foregroundStyle(status.color)
            Text(app.displayName)
            if !app.isObserved {
                Text("Paused")
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct WatchedAppMenuStatus {
    let isObserved: Bool
    let isRunning: Bool

    var iconName: String {
        guard isObserved else { return "pause.circle" }
        return isRunning ? "circle.fill" : "circle"
    }

    var color: Color {
        guard isObserved else { return .secondary }
        return isRunning ? .green : .secondary
    }
}
