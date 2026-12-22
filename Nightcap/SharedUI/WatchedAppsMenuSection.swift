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
            Label(
                MenuText.watchedAppTitle(app, isRunning: isRunning),
                systemImage: iconName
            )
        }
    }

    private var iconName: String {
        guard app.isObserved else { return "pause.circle" }
        return isRunning ? "circle.fill" : "circle"
    }
}
