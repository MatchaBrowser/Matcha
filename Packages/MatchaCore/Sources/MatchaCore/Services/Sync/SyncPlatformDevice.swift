import Foundation

/// How this device presents itself to sync (`SYNC.md` § 5): its name in the list of devices, and the mark of its
/// machine (a copy of the device on another machine draws a new identifier). Each platform gives its own
/// (`SyncPlatformDevice.mac`); by default, no mark.
public nonisolated struct SyncPlatformDevice: Sendable {
    public let name: @Sendable () -> String
    public let machineMark: @Sendable () -> String?

    public init(name: @escaping @Sendable () -> String, machineMark: @escaping @Sendable () -> String?) {
        self.name = name
        self.machineMark = machineMark
    }

    public static let unknown = SyncPlatformDevice(name: { "Device" }, machineMark: { nil })
}
