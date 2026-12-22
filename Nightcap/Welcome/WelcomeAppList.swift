import SwiftUI

struct WelcomeAppList: View {
    let apps: [WatchedApp]
    let watchedBundleIDs: Set<String>
    let onAdd: (WatchedApp) -> Void
    let onRemove: (WatchedApp) -> Void

    var body: some View {
        if apps.isEmpty {
            Text("No other apps are open. Open one, or choose Other App…")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 80)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(apps) { app in
                        Toggle(app.displayName, isOn: isWatched(app))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(12)
            }
            .frame(height: 160)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private func isWatched(_ app: WatchedApp) -> Binding<Bool> {
        Binding(
            get: { watchedBundleIDs.contains(app.bundleID) },
            set: { $0 ? onAdd(app) : onRemove(app) }
        )
    }
}
