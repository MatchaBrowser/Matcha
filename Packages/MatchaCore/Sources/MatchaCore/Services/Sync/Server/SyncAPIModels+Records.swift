import Foundation

// Bodies of the sync server's API v1 (`SYNC.md` § 4): binary data in standard base 64 (`Data`), dates in ISO 8601
// to the millisecond. Unknown fields are ignored.

/// A record as the server stores it: its content encrypted (`SYNC.md` § 4.6).
public nonisolated struct SyncServerRecord: Codable, Equatable, Sendable {
    public var id: UUID
    public var version: Int
    public var deleted: Bool?
    public var keyVersion: Int?
    public var payload: String
    public var updatedAt: Date?

    public init(
        id: UUID,
        version: Int,
        deleted: Bool? = nil,
        keyVersion: Int? = nil,
        payload: String,
        updatedAt: Date? = nil,
    ) {
        self.id = id
        self.version = version
        self.deleted = deleted
        self.keyVersion = keyVersion
        self.payload = payload
        self.updatedAt = updatedAt
    }
}

public nonisolated struct SyncChangesResponse: Codable, Sendable {
    public var changes: [SyncServerRecord]
    public var cursor: String
    public var hasMore: Bool

    public init(
        changes: [SyncServerRecord],
        cursor: String,
        hasMore: Bool,
    ) {
        self.changes = changes
        self.cursor = cursor
        self.hasMore = hasMore
    }
}

/// A sent change; `baseVersion` is written as `null` for a creation.
public nonisolated struct SyncServerChange: Codable, Equatable, Sendable {
    public var id: UUID
    public var baseVersion: Int?
    public var deleted: Bool
    public var keyVersion: Int
    public var payload: String

    public init(
        id: UUID,
        baseVersion: Int? = nil,
        deleted: Bool,
        keyVersion: Int,
        payload: String,
    ) {
        self.id = id
        self.baseVersion = baseVersion
        self.deleted = deleted
        self.keyVersion = keyVersion
        self.payload = payload
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(baseVersion, forKey: .baseVersion)
        try container.encode(deleted, forKey: .deleted)
        try container.encode(keyVersion, forKey: .keyVersion)
        try container.encode(payload, forKey: .payload)
    }
}

public nonisolated struct SyncPushRequest: Codable, Sendable {
    /// All the changes or none (`SYNC.md` § 4.6): the writes of the vault; omitted for an ordinary push.
    public var atomic: Bool?
    public var changes: [SyncServerChange]

    public init(
        atomic: Bool? = nil,
        changes: [SyncServerChange],
    ) {
        self.atomic = atomic
        self.changes = changes
    }
}

public nonisolated struct SyncServerPushResult: Codable, Sendable {
    public var id: UUID?
    /// `applied`, `conflict`, `rejected`, or `aborted` in the answer to an atomic push.
    public var status: String
    public var version: Int?
    public var current: SyncServerRecord?
    public var code: String?

    public init(
        id: UUID? = nil,
        status: String,
        version: Int? = nil,
        current: SyncServerRecord? = nil,
        code: String? = nil,
    ) {
        self.id = id
        self.status = status
        self.version = version
        self.current = current
        self.code = code
    }
}

public nonisolated struct SyncPushResponse: Codable, Sendable {
    public var results: [SyncServerPushResult]

    public init(
        results: [SyncServerPushResult],
    ) {
        self.results = results
    }
}
