import MatchaCore
import SwiftUI

/// Shown in a sheet (`.sheet(item:)`); the core's type, conforming here only.
extension SyncRecoveryKit: @retroactive Identifiable {
    public var id: String {
        recoveryKey
    }
}
