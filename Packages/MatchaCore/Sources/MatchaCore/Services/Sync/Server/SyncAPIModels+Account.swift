import Foundation

// Bodies of the sync server's API v1 (`SYNC.md` § 4): binary data in standard base 64 (`Data`), dates in ISO 8601
// to the millisecond. Unknown fields are ignored.

/// `GET /v1/account`.
public nonisolated struct SyncAccountDescription: Codable, Equatable, Sendable {
    public struct Usage: Codable, Equatable, Sendable {
        public var records: Int?
        public var blobs: Int?
        public var bytes: Int?

        public init(
            records: Int? = nil,
            blobs: Int? = nil,
            bytes: Int? = nil,
        ) {
            self.records = records
            self.blobs = blobs
            self.bytes = bytes
        }
    }

    public var accountId: UUID
    public var email: String
    public var createdAt: Date?
    public var usage: Usage?
    public var maxAccountBytes: Int?
    /// The account's avatar; nil without one.
    public var avatar: SyncAvatarDescription?

    public init(
        accountId: UUID,
        email: String,
        createdAt: Date? = nil,
        usage: Usage? = nil,
        maxAccountBytes: Int? = nil,
        avatar: SyncAvatarDescription? = nil,
    ) {
        self.accountId = accountId
        self.email = email
        self.createdAt = createdAt
        self.usage = usage
        self.maxAccountBytes = maxAccountBytes
        self.avatar = avatar
    }
}

/// Size and date of the account's encrypted avatar (`SYNC.md` § 4.4).
public nonisolated struct SyncAvatarDescription: Codable, Equatable, Sendable {
    public var size: Int?
    public var updatedAt: Date?

    public init(
        size: Int? = nil,
        updatedAt: Date? = nil,
    ) {
        self.size = size
        self.updatedAt = updatedAt
    }
}

public nonisolated struct SyncChangePasswordRequest: Codable, Sendable {
    public var authKey: Data
    public var kdf: SyncKDF
    public var newAuthKey: Data
    public var wrappedAccountKey: Data
    public var wrappedVaultRootKey: Data?

    public init(
        authKey: Data,
        kdf: SyncKDF,
        newAuthKey: Data,
        wrappedAccountKey: Data,
        wrappedVaultRootKey: Data? = nil,
    ) {
        self.authKey = authKey
        self.kdf = kdf
        self.newAuthKey = newAuthKey
        self.wrappedAccountKey = wrappedAccountKey
        self.wrappedVaultRootKey = wrappedVaultRootKey
    }
}

public nonisolated struct SyncChangeRecoveryRequest: Codable, Sendable {
    public var authKey: Data
    public var recovery: SyncKeyEnvelope

    public init(
        authKey: Data,
        recovery: SyncKeyEnvelope,
    ) {
        self.authKey = authKey
        self.recovery = recovery
    }
}

public nonisolated struct SyncChangeEmailRequest: Codable, Sendable {
    public var authKey: Data
    public var email: String

    public init(authKey: Data, email: String) {
        self.authKey = authKey
        self.email = email
    }
}

public nonisolated struct SyncAuthKeyRequest: Codable, Sendable {
    public var authKey: Data

    public init(
        authKey: Data,
    ) {
        self.authKey = authKey
    }
}

/// A device of the account (`GET /v1/devices`).
public nonisolated struct SyncDevice: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var createdAt: Date?
    public var lastSeenAt: Date?
    public var current: Bool?

    public init(
        id: UUID,
        name: String,
        createdAt: Date? = nil,
        lastSeenAt: Date? = nil,
        current: Bool? = nil,
    ) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.lastSeenAt = lastSeenAt
        self.current = current
    }
}

public nonisolated struct SyncDevicesResponse: Codable, Sendable {
    public var devices: [SyncDevice]

    public init(
        devices: [SyncDevice],
    ) {
        self.devices = devices
    }
}

public nonisolated struct SyncRenameDeviceRequest: Codable, Sendable {
    public var name: String

    public init(
        name: String,
    ) {
        self.name = name
    }
}
