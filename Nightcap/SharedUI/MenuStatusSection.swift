import SwiftUI

struct MenuStatusSection: View {
    let assertionHeld: Bool
    let assertionFailed: Bool
    let activeAppNames: [String]
    let onRetry: () -> Void

    var body: some View {
        if assertionHeld {
            Label(MenuText.awakeTitle(appNames: activeAppNames), systemImage: "cup.and.saucer.fill")
        } else if assertionFailed {
            Label("Couldn't Keep Mac Awake", systemImage: "exclamationmark.triangle")
            Button("Try Again") { onRetry() }
        } else {
            Label("Idle", systemImage: "moon.zzz")
            Text("Sleep allowed")
                .foregroundStyle(.secondary)
        }
    }
}
