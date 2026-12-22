import ComposableArchitecture
import SwiftUI

@main
struct NightcapApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    init() {
        appDelegate.store.send(.onAppear)
    }

    var body: some Scene {
        let store = appDelegate.store
        MenuBarExtra {
            MenuContentView(store: store)
        } label: {
            Image(systemName: store.assertionHeld
                  ? "cup.and.saucer.fill"
                  : "cup.and.saucer")
                .accessibilityLabel(MenuText.menuBarLabel(isAwake: store.assertionHeld))
        }
        .menuBarExtraStyle(.menu)
    }
}
