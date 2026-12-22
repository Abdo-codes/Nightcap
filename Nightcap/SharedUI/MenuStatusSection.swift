import SwiftUI

struct MenuStatusSection: View {
    let assertionHeld: Bool
    let activeAppNames: [String]

    var body: some View {
        if assertionHeld {
            Label(MenuText.awakeTitle(appNames: activeAppNames), systemImage: "cup.and.saucer.fill")
        } else {
            Label("Idle", systemImage: "moon.zzz")
            Text("Sleep allowed")
                .foregroundStyle(.secondary)
        }
    }
}
