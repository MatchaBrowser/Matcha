import Foundation

// Bodies of the sync server's API v1 (`SYNC.md` § 4): binary data in standard base 64 (`Data`), dates in ISO 8601
// to the millisecond. Unknown fields are ignored.

/// `GET /v1/server`.
public nonisolated struct SyncServerInfo: Codable, Equatable, Sendable {
    public struct Limits: Codable, Equatable, Sendable {
        public var maxPayloadBytes: Int?
        public var maxChangesPerPush: Int?
        public var maxRequestBytes: Int?
        public var maxBlobBytes: Int?
        public var maxAvatarBytes: Int?
        public var maxAccountBytes: Int?

        public init(
            maxPayloadBytes: Int? = nil,
            maxChangesPerPush: Int? = nil,
            maxRequestBytes: Int? = nil,
            maxBlobBytes: Int? = nil,
            maxAvatarBytes: Int? = nil,
            maxAccountBytes: Int? = nil,
        ) {
            self.maxPayloadBytes = maxPayloadBytes
            self.maxChangesPerPush = maxChangesPerPush
            self.maxRequestBytes = maxRequestBytes
            self.maxBlobBytes = maxBlobBytes
            self.maxAvatarBytes = maxAvatarBytes
            self.maxAccountBytes = maxAccountBytes
        }
    }

    public var api: Int
    public var software: String?
    /// `open`, `invitation` or `closed`.
    public var registration: String?
    public var limits: Limits?
    public var minimumIterations: Int?
    public var maximumIterations: Int?
    public var features: [String]?

    public init(
        api: Int,
        software: String? = nil,
        registration: String? = nil,
        limits: Limits? = nil,
        minimumIterations: Int? = nil,
        maximumIterations: Int? = nil,
        features: [String]? = nil,
    ) {
        self.api = api
        self.software = software
        self.registration = registration
        self.limits = limits
        self.minimumIterations = minimumIterations
        self.maximumIterations = maximumIterations
        self.features = features
    }

    public var requiresInvitation: Bool {
        registration == "invitation"
    }

    public var isRegistrationClosed: Bool {
        registration == "closed"
    }

    public var hasEvents: Bool {
        features?.contains("events") == true
    }

    public var hasBlobs: Bool {
        features?.contains("blobs") == true
    }

    /// The server keeps the envelopes of the vault root key and takes atomic pushes (`SYNC.md` § 4.2).
    public var hasVault: Bool {
        features?.contains("vault") == true
    }

    /// The server keeps the account's avatar (`SYNC.md` § 4.4); without it, the avatar setting is hidden.
    public var hasAvatar: Bool {
        features?.contains("avatar") == true
    }

    /// Largest encrypted avatar the server keeps (`SYNC.md` § 4.2, 264 KiB by default).
    public var maximumAvatarBytes: Int {
        limits?.maxAvatarBytes ?? 270_336
    }

    /// Largest encrypted package the server keeps (`SYNC.md` § 4.2, 21 MiB by default).
    public var maximumBlobBytes: Int {
        limits?.maxBlobBytes ?? 22_020_096
    }

    /// Largest image of an avatar: the encrypted size allowed, less the padding and the encryption's overhead.
    public var maximumAvatarImageBytes: Int {
        min(256 * 1024, maximumAvatarBytes - SyncCrypto.avatarPadding - 29)
    }

    /// Iterations used for a new account or password: this Matcha's minimum, raised to the server's if it asks for
    /// more (within this Matcha's bounds).
    public var iterations: Int {
        min(max(minimumIterations ?? SyncKDF.minimumIterations, SyncKDF.minimumIterations), SyncKDF.maximumIterations)
    }
}

/// A checked server: its normalized address and its description.
public nonisolated struct SyncServerEndpoint: Equatable, Sendable {
    public let address: SyncServerAddress
    public let info: SyncServerInfo

    public init(
        address: SyncServerAddress,
        info: SyncServerInfo,
    ) {
        self.address = address
        self.info = info
    }
}

/// This Mac, as the server knows it.
public nonisolated struct SyncDeviceDescription: Codable, Equatable, Sendable {
    public var id: UUID
    public var name: String

    public init(
        id: UUID,
        name: String,
    ) {
        self.id = id
        self.name = name
    }
}

/// Account key wrapped by another key, and the key that proves it is known; the vault root key too, wrapped by the
/// same key (`VAULT.md` § 2.2), absent for an account without a vault.
public nonisolated struct SyncKeyEnvelope: Codable, Equatable, Sendable {
    public var authKey: Data
    public var wrappedAccountKey: Data
    public var wrappedVaultRootKey: Data?

    public init(
        authKey: Data,
        wrappedAccountKey: Data,
        wrappedVaultRootKey: Data? = nil,
    ) {
        self.authKey = authKey
        self.wrappedAccountKey = wrappedAccountKey
        self.wrappedVaultRootKey = wrappedVaultRootKey
    }
}

/// Answer of the routes that open a session (`SYNC.md` § 4.3).
public nonisolated struct SyncSessionResponse: Codable, Equatable, Sendable {
    public var accountId: UUID
    public var deviceId: UUID
    public var accessToken: String
    public var refreshToken: String
    public var expiresIn: Int?
    public var wrappedAccountKey: Data
    /// Absent for an account without a vault (`SYNC.md` § 4.3).
    public var wrappedVaultRootKey: Data?
    public var keyVersion: Int?

    public init(
        accountId: UUID,
        deviceId: UUID,
        accessToken: String,
        refreshToken: String,
        expiresIn: Int? = nil,
        wrappedAccountKey: Data,
        wrappedVaultRootKey: Data? = nil,
        keyVersion: Int? = nil,
    ) {
        self.accountId = accountId
        self.deviceId = deviceId
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresIn = expiresIn
        self.wrappedAccountKey = wrappedAccountKey
        self.wrappedVaultRootKey = wrappedVaultRootKey
        self.keyVersion = keyVersion
    }
}

public nonisolated struct SyncPreloginRequest: Codable, Sendable {
    public var email: String

    public init(email: String) {
        self.email = email
    }
}

public nonisolated struct SyncPreloginResponse: Codable, Sendable {
    public var kdf: SyncKDF

    public init(
        kdf: SyncKDF,
    ) {
        self.kdf = kdf
    }
}

public nonisolated struct SyncCreateAccountRequest: Codable, Sendable {
    public var email: String
    public var invitation: String?
    public var kdf: SyncKDF
    public var authKey: Data
    public var wrappedAccountKey: Data
    public var wrappedVaultRootKey: Data?
    public var recovery: SyncKeyEnvelope
    public var device: SyncDeviceDescription

    public init(
        email: String,
        invitation: String? = nil,
        kdf: SyncKDF,
        authKey: Data,
        wrappedAccountKey: Data,
        wrappedVaultRootKey: Data? = nil,
        recovery: SyncKeyEnvelope,
        device: SyncDeviceDescription,
    ) {
        self.email = email
        self.invitation = invitation
        self.kdf = kdf
        self.authKey = authKey
        self.wrappedAccountKey = wrappedAccountKey
        self.wrappedVaultRootKey = wrappedVaultRootKey
        self.recovery = recovery
        self.device = device
    }
}

public nonisolated struct SyncLoginRequest: Codable, Sendable {
    public var email: String
    public var authKey: Data
    public var device: SyncDeviceDescription

    public init(
        email: String,
        authKey: Data,
        device: SyncDeviceDescription,
    ) {
        self.email = email
        self.authKey = authKey
        self.device = device
    }
}

public nonisolated struct SyncRefreshRequest: Codable, Sendable {
    public var refreshToken: String

    public init(
        refreshToken: String,
    ) {
        self.refreshToken = refreshToken
    }
}

public nonisolated struct SyncRefreshResponse: Codable, Sendable {
    public var accessToken: String
    public var refreshToken: String
    public var expiresIn: Int?

    public init(accessToken: String, refreshToken: String, expiresIn: Int? = nil) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresIn = expiresIn
    }
}

public nonisolated struct SyncRecoverStartRequest: Codable, Sendable {
    public var email: String
    public var recoveryAuthKey: Data

    public init(
        email: String,
        recoveryAuthKey: Data,
    ) {
        self.email = email
        self.recoveryAuthKey = recoveryAuthKey
    }
}

public nonisolated struct SyncRecoverStartResponse: Codable, Sendable {
    public var recoveryToken: String
    public var expiresIn: Int?
    public var recoveryWrappedAccountKey: Data
    public var recoveryWrappedVaultRootKey: Data?

    public init(
        recoveryToken: String,
        expiresIn: Int? = nil,
        recoveryWrappedAccountKey: Data,
        recoveryWrappedVaultRootKey: Data? = nil,
    ) {
        self.recoveryToken = recoveryToken
        self.expiresIn = expiresIn
        self.recoveryWrappedAccountKey = recoveryWrappedAccountKey
        self.recoveryWrappedVaultRootKey = recoveryWrappedVaultRootKey
    }
}

public nonisolated struct SyncRecoverFinishRequest: Codable, Sendable {
    public var recoveryToken: String
    public var kdf: SyncKDF
    public var authKey: Data
    public var wrappedAccountKey: Data
    public var wrappedVaultRootKey: Data?
    public var recovery: SyncKeyEnvelope?
    public var device: SyncDeviceDescription

    public init(
        recoveryToken: String,
        kdf: SyncKDF,
        authKey: Data,
        wrappedAccountKey: Data,
        wrappedVaultRootKey: Data? = nil,
        recovery: SyncKeyEnvelope? = nil,
        device: SyncDeviceDescription,
    ) {
        self.recoveryToken = recoveryToken
        self.kdf = kdf
        self.authKey = authKey
        self.wrappedAccountKey = wrappedAccountKey
        self.wrappedVaultRootKey = wrappedVaultRootKey
        self.recovery = recovery
        self.device = device
    }
}
