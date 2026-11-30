import Foundation
import OSLog

/// Sync configuration of this Mac, not synced (`SYNC.md` § 1): the mode, the server and the account, and why this Mac
/// is signed out while sync stays on. Kept in `UserDefaults`, read leniently. Pure type.
public nonisolated struct SyncConfiguration: Codable, Equatable, Sendable {
    public static let defaultsKey = "syncConfiguration"

    public enum Mode: String, Codable, Sendable {
        case off
        case privateServer
    }

    /// Why this Mac is signed out of its account (`SYNC.md` § 5).
    public enum SignedOutReason: String, Codable, Sendable {
        /// Disconnected from another device, or after a password change elsewhere.
        case deviceRevoked
        /// Account deleted from another device.
        case accountDeleted
        /// Tokens unknown to the server: signing in again is needed.
        case sessionExpired
        /// This Mac is a copy of another one (Migration Assistant, Time Machine): signing in again draws its own identity.
        case copiedMac
    }

    public var mode = Mode.off
    public var server: SyncServerAddress?
    public var accountID: UUID?
    public var email: String?
    /// Description of the server, kept for launching sync without waiting for it (limits, events, packages).
    public var serverInfo: SyncServerInfo?
    public var signedOutReason: SignedOutReason?
    /// Date of the account's avatar kept in cache: downloaded again only when the server announces another one.
    public var avatarUpdatedAt: Date?
    /// Date of an avatar that couldn't be read: not downloaded again until the server announces another one (review
    /// SY37).
    public var unreadableAvatarAt: Date?
    /// A new recovery key was made and its kit not saved yet: the old key no longer works (review SY12). Kept across
    /// launches; the settings ask for a new kit.
    public var isRecoveryKitUnsaved = false

    public init() {}

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        mode = container.lenient(Mode.self, forKey: .mode) ?? .off
        server = container.lenient(SyncServerAddress.self, forKey: .server)
        accountID = container.lenient(UUID.self, forKey: .accountID)
        email = container.lenient(String.self, forKey: .email)
        serverInfo = container.lenient(SyncServerInfo.self, forKey: .serverInfo)
        signedOutReason = container.lenient(SignedOutReason.self, forKey: .signedOutReason)
        avatarUpdatedAt = container.lenient(Date.self, forKey: .avatarUpdatedAt)
        unreadableAvatarAt = container.lenient(Date.self, forKey: .unreadableAvatarAt)
        isRecoveryKitUnsaved = container.lenient(Bool.self, forKey: .isRecoveryKitUnsaved) ?? false
    }

    public static func load(from defaults: UserDefaults) -> SyncConfiguration {
        guard let data = defaults.data(forKey: defaultsKey) else {
            return SyncConfiguration()
        }
        do {
            return try SyncCoding.decoder().decode(SyncConfiguration.self, from: data)
        } catch {
            Logger.sync.error("Sync configuration unreadable: \(error.logSummary, privacy: .public)")
            return SyncConfiguration()
        }
    }

    /// A configuration that can't be encoded keeps the previous one, rather than erasing it (review TR4).
    public func save(to defaults: UserDefaults) {
        do {
            try defaults.set(SyncCoding.encoder().encode(self), forKey: Self.defaultsKey)
        } catch {
            Logger.sync.error("Sync configuration not saved: \(error.logSummary, privacy: .public)")
        }
    }

    /// Identifier typed by the user, as client and server compare it: without spaces around, in lowercase
    /// (`SYNC.md` § 4.1).
    public static func normalizedEmail(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

/// What the user must keep (`SYNC.md` § 3.3): the server's address, the identifier, the Secret Key (with the master
/// password, it signs in a new Mac) and the recovery key (it replaces both when the password is forgotten). Shown once,
/// saved as a PDF or printed before continuing.
public nonisolated struct SyncRecoveryKit: Equatable, Sendable {
    public let server: SyncServerAddress
    public let email: String
    public let secretKey: String
    public let recoveryKey: String

    public init(
        server: SyncServerAddress,
        email: String,
        secretKey: String,
        recoveryKey: String,
    ) {
        self.server = server
        self.email = email
        self.secretKey = secretKey
        self.recoveryKey = recoveryKey
    }
}
