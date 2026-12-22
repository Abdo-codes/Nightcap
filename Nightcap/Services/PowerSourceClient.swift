import Dependencies
import DependenciesMacros
import Foundation
@preconcurrency import IOKit.ps

@DependencyClient
struct PowerSourceClient: Sendable {
    var current: @Sendable () -> PowerSource = { .mains }
    var changes: @Sendable () -> AsyncStream<PowerSource> = { .finished }
}

extension PowerSourceClient: DependencyKey {
    static let liveValue = PowerSourceClient(
        current: { readPowerSource() },
        changes: {
            AsyncStream { continuation in
                nonisolated(unsafe) let box = Unmanaged.passRetained(ContinuationBox(continuation))
                let callback: IOPowerSourceCallbackType = { context in
                    guard let context else { return }
                    Unmanaged<ContinuationBox>.fromOpaque(context).takeUnretainedValue()
                        .continuation.yield(readPowerSource())
                }
                guard let created = IOPSNotificationCreateRunLoopSource(callback, box.toOpaque()) else {
                    box.release()
                    continuation.finish()
                    return
                }
                nonisolated(unsafe) let source = created.takeRetainedValue()
                CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
                continuation.onTermination = { _ in
                    // The callback runs on the main queue's thread, so free its context there.
                    DispatchQueue.main.async {
                        CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .defaultMode)
                        box.release()
                    }
                }
            }
        }
    )

    static let testValue = PowerSourceClient(current: { .mains }, changes: { .finished })
}

private final class ContinuationBox {
    let continuation: AsyncStream<PowerSource>.Continuation
    init(_ continuation: AsyncStream<PowerSource>.Continuation) { self.continuation = continuation }
}

private func readPowerSource() -> PowerSource {
    guard
        let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
        let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
    else { return .mains }

    for source in list {
        guard
            let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
            details[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
            let capacity = details[kIOPSCurrentCapacityKey] as? Int,
            let maximum = details[kIOPSMaxCapacityKey] as? Int, maximum > 0
        else { continue }
        return PowerSource(
            hasBattery: true,
            isOnBattery: details[kIOPSPowerSourceStateKey] as? String == kIOPSBatteryPowerValue,
            percent: capacity * 100 / maximum
        )
    }
    return .mains
}

extension DependencyValues {
    var powerSourceClient: PowerSourceClient {
        get { self[PowerSourceClient.self] }
        set { self[PowerSourceClient.self] = newValue }
    }
}
