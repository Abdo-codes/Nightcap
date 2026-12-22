import XCTest
@testable import Nightcap

final class MenuTextTests: XCTestCase {
    func test_awake_title_names_the_apps() {
        XCTAssertEqual(MenuText.awakeTitle(appNames: ["Ghostty"]), "Awake for Ghostty")
        XCTAssertEqual(MenuText.awakeTitle(appNames: ["Ghostty", "Xcode"]), "Awake for Ghostty and Xcode")
        XCTAssertEqual(MenuText.awakeTitle(appNames: ["Ghostty", "Xcode", "Zoom"]), "Awake for Ghostty and 2 more")
    }

    func test_watched_app_title_says_its_state() {
        var app = WatchedApp(bundleID: "com.mitchellh.ghostty", displayName: "Ghostty")
        XCTAssertEqual(MenuText.watchedAppTitle(app, isRunning: true), "Ghostty, running")
        XCTAssertEqual(MenuText.watchedAppTitle(app, isRunning: false), "Ghostty, not running")
        app.isObserved = false
        XCTAssertEqual(MenuText.watchedAppTitle(app, isRunning: true), "Ghostty, paused")
    }

    func test_menu_bar_label_says_whether_sleep_is_held() {
        XCTAssertEqual(MenuText.menuBarLabel(isAwake: true), "Nightcap, keeping Mac awake")
        XCTAssertEqual(MenuText.menuBarLabel(isAwake: false), "Nightcap, sleep allowed")
    }
}
