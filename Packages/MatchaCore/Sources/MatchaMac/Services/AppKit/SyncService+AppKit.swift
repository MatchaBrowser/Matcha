import Foundation
import MatchaCore

public extension SyncPlatformDevice {
    /// This Mac: its name in the list of devices, and the mark of its machine (`SyncMachineMark`).
    static let mac = SyncPlatformDevice(
        name: { Host.current().localizedName ?? "Mac" },
        machineMark: { SyncMachineMark.current() },
    )
}
