import AppKit
import ComposableArchitecture
import SwiftUI

/// Nightcap has no Dock icon, so this small window shows new users where it went.
@MainActor
final class WelcomeWindow {
    private var window: NSWindow?
    private var becameKey: (any NSObjectProtocol)?

    func show(store: StoreOf<AppFeature>) {
        let window = window ?? makeWindow(store: store)
        self.window = window
        store.send(.runningAppCandidatesRefreshRequested)
        store.send(.welcomeBecameActive)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow(store: StoreOf<AppFeature>) -> NSWindow {
        let view = WelcomeView(store: store) { [weak self] in self?.window?.close() }
        let content = NSHostingController(rootView: view)
        let window = NSWindow(contentViewController: content)
        window.title = "Welcome to Nightcap"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        // SwiftUI has not laid out yet, so without this the window opens 1 point wide.
        window.setContentSize(content.view.fittingSize)
        window.center()
        // People come back here after approving Nightcap in System Settings.
        becameKey = NotificationCenter.default.addObserver(
            forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main
        ) { _ in
            MainActor.assumeIsolated { _ = store.send(.welcomeBecameActive) }
        }
        return window
    }
}
