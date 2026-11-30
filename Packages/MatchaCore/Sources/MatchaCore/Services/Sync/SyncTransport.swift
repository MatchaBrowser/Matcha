import Foundation

/// Sync transport: what differs between a server (`SyncServerTransport`) and iCloud (postponed). It prepares and
/// sends batches, reads changes since a cursor, and encrypts or decrypts contents (`SYNC.md` § 3.5): the engine only
/// sees plaintext contents.
public protocol SyncTransport: Sendable {
    /// Number of changes per push (`maxChangesPerPush`).
    var maxChangesPerPush: Int { get }

    /// The batch as it will leave (encrypted contents for a server) with its key. The engine keeps it until the
    /// answer, and sends it again exactly as it is after a network error or a restart (`SYNC.md` § 4.6).
    func prepare(_ changes: [SyncOutgoingChange]) throws -> SyncPreparedBatch

    /// Sends `batch`; one result per change, in the order of `batch.changes`: the server transport matches its
    /// answers by identifier, and an answer without one for each change is unreadable (review SY2).
    func push(_ batch: SyncPreparedBatch) async throws -> [SyncPushResult]

    /// Changes written after `cursor` (nil: from the beginning), by increasing version. Throws
    /// `SyncTransportError.cursorExpired` if the cursor is too old.
    func changes(since cursor: String?) async throws -> SyncChangePage

    /// True if the transport stores extension packages (`SYNC.md` § 4.7); otherwise, an extension installed from a
    /// file travels without its package.
    var supportsBlobs: Bool { get }

    /// Uploads an already encrypted package; no effect if the same one already exists under this identifier.
    func putBlob(_ data: Data, id: UUID) async throws

    /// Encrypted package `id`; throws `SyncTransportError.blobNotFound` if it is not there (yet).
    func blob(id: UUID) async throws -> Data

    /// Deletes the package `id` (no error if it does not exist).
    func deleteBlob(id: UUID) async throws

    /// This Mac's time minus the server's, in seconds, read before sending anything (`SYNC.md` § 2.8, review SY9); nil
    /// if it can't be known.
    func clockLead() async -> TimeInterval?
}

public extension SyncTransport {
    func clockLead() async -> TimeInterval? {
        nil
    }

    /// A batch whose changes the transport sends itself, in clear text (tests).
    func prepare(_ changes: [SyncOutgoingChange]) throws -> SyncPreparedBatch {
        SyncPreparedBatch(key: UUID(), changes: changes, body: Data())
    }
}

/// Sent change: `baseVersion` is the version it is based on, nil for a creation.
public nonisolated struct SyncOutgoingChange: Codable, Equatable, Sendable {
    public let id: UUID
    public let baseVersion: Int?
    public let content: SyncContent

    public init(
        id: UUID,
        baseVersion: Int? = nil,
        content: SyncContent,
    ) {
        self.id = id
        self.baseVersion = baseVersion
        self.content = content
    }
}

/// Batch ready to leave: its changes, its `Idempotency-Key`, and the body a server's transport sends (encrypted
/// contents, drawn with random nonces: encrypting again would give another body, refused under the same key).
public nonisolated struct SyncPreparedBatch: Codable, Equatable, Sendable {
    public var key: UUID
    public var changes: [SyncOutgoingChange]
    public var body: Data

    public init(
        key: UUID,
        changes: [SyncOutgoingChange],
        body: Data,
    ) {
        self.key = key
        self.changes = changes
        self.body = body
    }
}

/// Record read from the server. `content` is nil if it could not be decrypted or read: it is then ignored, and never
/// overwritten.
public nonisolated struct SyncRemoteRecord: Equatable, Sendable {
    public let id: UUID
    public let version: Int
    public let content: SyncContent?

    public init(id: UUID, version: Int, content: SyncContent?) {
        self.id = id
        self.version = version
        self.content = content
    }
}

/// Outcome of a sent change (`SYNC.md` § 4.6).
public nonisolated enum SyncPushResult: Equatable, Sendable {
    case applied(version: Int)
    /// `baseVersion` was no longer the server's version: nothing is written, here is the current record; nil if the
    /// server doesn't know the identifier (never written, or deletion purged).
    case conflict(current: SyncRemoteRecord?)
    case rejected(code: String)
}

/// Codes of a refused change (`SYNC.md` § 4.6).
public nonisolated enum SyncRejectionCode {
    public static let payloadTooLarge = "payload_too_large"
    public static let quotaExceeded = "quota_exceeded"
    public static let invalidPayload = "invalid_payload"
}

/// A page of changes read.
public nonisolated struct SyncChangePage: Equatable, Sendable {
    public let records: [SyncRemoteRecord]
    public let cursor: String
    public let hasMore: Bool

    public init(
        records: [SyncRemoteRecord],
        cursor: String,
        hasMore: Bool,
    ) {
        self.records = records
        self.cursor = cursor
        self.hasMore = hasMore
    }
}

public nonisolated enum SyncTransportError: Error, Equatable {
    /// Cursor too old (`410 cursor_expired`): read everything again from the beginning.
    case cursorExpired
    /// Missing package (`404`): it may arrive later.
    case blobNotFound
    /// Another package already has this identifier (`409 blob_exists`).
    case blobExists
    /// The batch is too big for one request (`413 request_too_large`): to split.
    case batchTooLarge
}
