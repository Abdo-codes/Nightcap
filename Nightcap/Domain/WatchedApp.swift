import Foundation

struct WatchedApp: Codable, Equatable, Identifiable, Sendable {
    var bundleID: String
    var displayName: String
    var isObserved: Bool
    /// Set only while the app is paused for a limited time.
    var pausedUntil: Date?
    // Keep the intended local morning across travel, including while Nightcap is
    // closed. Older lists only have an absolute deadline, which we still honor.
    private var localMorning: DateComponents?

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
        localMorning = try container.decodeIfPresent(DateComponents.self, forKey: .localMorning)
    }

    var id: String { bundleID }

    mutating func setObservation(_ enabled: Bool) {
        isObserved = enabled
        pausedUntil = nil
        localMorning = nil
    }

    mutating func pause(until morning: Date, in zone: TimeZone) {
        isObserved = false
        pausedUntil = morning
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        localMorning = calendar.dateComponents([.year, .month, .day, .hour], from: morning)
    }

    mutating func refreshPause(at now: Date, in zone: TimeZone) {
        guard let deadline = pausedUntil else { return }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let morning = localMorning.flatMap { calendar.date(from: $0) } ?? deadline
        if morning <= now {
            setObservation(true)
        } else {
            pausedUntil = morning
        }
    }

    /// Nightcap and Finder never quit on their own, so watching either would keep
    /// the Mac awake all the time.
    static func canWatch(bundleID: String) -> Bool {
        bundleID != "com.apple.finder" && bundleID != Bundle.main.bundleIdentifier
    }
}
