import AppKit
import ComposableArchitecture

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = Store(initialState: AppFeature.State()) { AppFeature() }
    private let welcomeWindow = WelcomeWindow()

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard !isTesting else { return }
        if store.isFirstRun {
            welcomeWindow.show(store: store)
        }
        store.send(.welcomeShown)
    }

    /// Opening Nightcap again is what people do when they can't find it.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        welcomeWindow.show(store: store)
        return false
    }
}
