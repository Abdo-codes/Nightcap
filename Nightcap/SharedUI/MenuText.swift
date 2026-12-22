import Foundation

/// Words for the menu and the menu bar icon.
///
/// A native menu can drop colors and extra views from a row, so each row says its
/// state in one title string.
enum MenuText {
    static func awakeTitle(appNames: [String]) -> String {
        switch appNames.count {
        case 0: "Keeping Mac Awake"
        case 1: "Awake for \(appNames[0])"
        case 2: "Awake for \(appNames[0]) and \(appNames[1])"
        default: "Awake for \(appNames[0]) and \(appNames.count - 1) more"
        }
    }

    static func watchedAppTitle(_ app: WatchedApp, isRunning: Bool) -> String {
        guard app.isObserved else { return "\(app.displayName), paused" }
        return isRunning ? "\(app.displayName), running" : "\(app.displayName), not running"
    }

    static func menuBarLabel(isAwake: Bool) -> String {
        isAwake ? "Nightcap, keeping Mac awake" : "Nightcap, sleep allowed"
    }
}
