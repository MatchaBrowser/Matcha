import Foundation
import Observation
import OSLog

/// Package of an extension installed from a file, as sent (or received) by sync (`SYNC.md` § 2.5): its version, the
/// identifier of the encrypted package, its key, its digest and its size. Pure type.
public nonisolated struct SyncedPackage: Codable, Equatable, Sendable {
    public var version: String?
    public var blobID: UUID
    public var blobKey: Data
    public var sha256: String
    public var size: Int
    public var fileName: String

    /// Origin of an extension for sync.
    public var source: SyncExtensionSource {
        .package(blobID: blobID, blobKey: blobKey.base64EncodedString(), sha256: sha256, size: size, fileName: fileName)
    }

    /// Package described by `source`, if it is complete.
    public init?(source: SyncExtensionSource, version: String?) {
        guard source.kind == .package, let blobID = source.blobId, let key = source.blobKey.flatMap({ Data(base64Encoded: $0) }),
              key.count == 32, let sha256 = source.sha256, let size = source.size
        else {
            return nil
        }
        self.init(version: version, blobID: blobID, blobKey: key, sha256: sha256, size: size, fileName: source.fileName ?? "extension.zip")
    }

    public init(version: String?, blobID: UUID, blobKey: Data, sha256: String, size: Int, fileName: String) {
        self.version = version
        self.blobID = blobID
        self.blobKey = blobKey
        self.sha256 = sha256
        self.size = size
        self.fileName = fileName
    }
}

/// A package that couldn't be sent, for one version of an extension (review SY16): too large, it isn't tried again for
/// this version; refused by the server, it waits 1 minute, doubled at each attempt, 6 hours at most. Pure type.
public nonisolated struct SyncedPackageFailure: Codable, Equatable, Sendable {
    public static let firstDelay: TimeInterval = 60
    public static let maximumDelay: TimeInterval = 6 * 60 * 60

    public var version: String?
    public var isTooLarge: Bool
    public var attempts: Int
    public var failedAt: Date

    public init(
        version: String? = nil,
        isTooLarge: Bool,
        attempts: Int,
        failedAt: Date,
    ) {
        self.version = version
        self.isTooLarge = isTooLarge
        self.attempts = attempts
        self.failedAt = failedAt
    }

    public func allowsAttempt(at now: Date) -> Bool {
        guard !isTooLarge else {
            return false
        }
        let delay = min(Self.firstDelay * pow(2, Double(max(attempts - 1, 0))), Self.maximumDelay)
        return now >= failedAt.addingTimeInterval(delay)
    }
}
