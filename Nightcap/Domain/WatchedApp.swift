import Foundation

struct WatchedApp: Codable, Equatable, Identifiable, Sendable {
    var bundleID: String
    var displayName: String
    var isObserved: Bool
    /// Set only while the app is paused for a limited time.
    var pausedUntil: Date?

    init(bundleID: String, displayName: String, isObserved: Bool = true) {
        self.bundleID = bundleID
        self.displayName = displayName
        self.isObserved = isObserved
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        bundleID = try container.decode(String.self, forKey: .bundleID)
        displayName = try container.decode(String.self, forKey: .displayName)
        isObserved = try container.decodeIfPresent(Bool.self, forKey: .isObserved) ?? true
        pausedUntil = try container.decodeIfPresent(Date.self, forKey: .pausedUntil)
    }

    var id: String { bundleID }

    /// Nightcap and Finder never quit on their own, so watching either would keep
    /// the Mac awake all the time.
    static func canWatch(bundleID: String) -> Bool {
        bundleID != "com.apple.finder" && bundleID != Bundle.main.bundleIdentifier
    }
}
