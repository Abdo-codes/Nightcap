import SwiftUI

struct MenuStatusSection: View {
    let assertionHeld: Bool
    let assertionFailed: Bool
    let isReleasedForBattery: Bool
    let activeAppNames: [String]
    let onRetry: () -> Void

    var body: some View {
        if assertionHeld {
            Label(MenuText.awakeTitle(appNames: activeAppNames), systemImage: "cup.and.saucer.fill")
        } else if isReleasedForBattery {
            Label("Battery Low", systemImage: "battery.25percent")
            Text("Sleep allowed until you plug in")
                .foregroundStyle(.secondary)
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
