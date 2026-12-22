import Foundation

struct PowerSource: Equatable, Sendable {
    static let lowPercent = 20
    /// A Mac without a battery, or one whose power state is unknown.
    static let mains = PowerSource(hasBattery: false, isOnBattery: false, percent: 100)

    var hasBattery: Bool
    var isOnBattery: Bool
    var percent: Int

    var isLow: Bool { isOnBattery && percent < Self.lowPercent }
}
