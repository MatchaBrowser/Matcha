import Foundation

/// Error answered by a sync server (`application/problem+json`, `SYNC.md` § 4.8): its stable `code`, from which the
/// interface writes its own translated message, and the wait asked by `Retry-After`.
public nonisolated struct SyncServerError: Error, Equatable, Sendable {
    public let status: Int
    public let code: String
    /// Seconds to wait before trying again, read from `Retry-After` (a number of seconds or an HTTP date, between 1 s
    /// and 1 h) whatever the status (`SyncRetryAfter`).
    public let retryAfter: TimeInterval?

    public init(status: Int, code: String, retryAfter: TimeInterval? = nil) {
        self.status = status
        self.code = code
        self.retryAfter = retryAfter
    }

    public static let invalidRequest = "invalid_request"
    public static let weakKDF = "weak_kdf"
    public static let invalidCredentials = "invalid_credentials"
    public static let tokenExpired = "token_expired"
    public static let invalidToken = "invalid_token"
    public static let deviceRevoked = "device_revoked"
    public static let accountDeleted = "account_deleted"
    public static let registrationClosed = "registration_closed"
    public static let invitationRequired = "invitation_required"
    public static let notFound = "not_found"
    public static let emailTaken = "email_taken"
    public static let blobExists = "blob_exists"
    public static let cursorExpired = "cursor_expired"
    public static let requestTooLarge = "request_too_large"
    public static let blobTooLarge = "blob_too_large"
    public static let unsupportedClient = "unsupported_client"
    public static let rateLimited = "rate_limited"
    public static let serverError = "server_error"
    public static let quotaExceeded = "quota_exceeded"
    public static let unavailable = "unavailable"

    /// This Mac is no longer signed in: revoked, account deleted, or tokens unknown.
    public var endsSession: Bool {
        [Self.deviceRevoked, Self.accountDeleted, Self.invalidToken].contains(code)
    }
}

/// In the logs, the HTTP status rather than the case's index (review SY39); the code is logged apart.
nonisolated extension SyncServerError: CustomNSError {
    public static var errorDomain: String {
        "SyncServerError"
    }

    public var errorCode: Int {
        status
    }
}

/// Problems on this Mac's side, before or after the server.
public nonisolated enum SyncClientError: Error, Equatable, Sendable {
    /// Not a sync server, or another version of the API.
    case notASyncServer
    /// The answer couldn't be read.
    case unreadableAnswer
    /// Not signed in to a sync account.
    case signedOut
    /// The account key couldn't be opened: envelope tampered with, or another password.
    case accountKeyUnreadable
    /// The keychain refused (locked, access denied): an error, not an absence.
    case keychain(OSStatus)
    /// The envelope of the vault root key doesn't open: replaced on the server, or another password
    /// (`VAULT.md` § 7.1).
    case vaultEnvelopeUnreadable
}

/// Problem object of an error answer.
public nonisolated struct SyncProblem: Decodable, Sendable {
    public var status: Int?
    public var code: String?
    public var title: String?

    public init(
        status: Int? = nil,
        code: String? = nil,
        title: String? = nil,
    ) {
        self.status = status
        self.code = code
        self.title = title
    }
}
