import Foundation
import MatchaCore

/// Message shown for a sync error: written by Matcha from the error's stable code (`SYNC.md` § 4.1), never the
/// server's text.
public enum SyncErrorText {
    public static func message(for error: any Error) -> String {
        if let problem = error as? SyncServerAddress.Problem {
            return problem == .insecure
                ? String(localized: "The address must start with https://. Only this Mac's own server can use http://.", bundle: .module)
                : String(localized: "This address isn't valid.", bundle: .module)
        }
        if let error = error as? SyncServerError {
            return message(forCode: error.code)
        }
        if let error = error as? SyncClientError {
            return message(for: error)
        }
        if let error = error as? SyncCryptoError {
            return message(for: error)
        }
        if let error = error as? URLError {
            return message(for: error)
        }
        return String(localized: "Sync failed.", bundle: .module, comment: "Settings > Sync: unknown error")
    }

    public static func message(forCode code: String) -> String {
        messages[code] ?? String(localized: "The server had a problem. Try again later.", bundle: .module)
    }

    /// Messages of the server's codes (`SYNC.md` § 4.8).
    private static var messages: [String: String] {
        [
            // The server can't tell a wrong password from a wrong Secret Key (SYNC.md § 3.4).
            SyncServerError.invalidCredentials: String(
                localized: "The email, the password or the Secret Key is incorrect.",
                bundle: .module,
            ),
            SyncServerError.registrationClosed: String(localized: "This server doesn't accept new accounts.", bundle: .module),
            SyncServerError.invitationRequired: String(
                localized: "An invitation code is required, or the one entered isn't valid.",
                bundle: .module,
            ),
            SyncServerError.emailTaken: String(localized: "An account already uses this email.", bundle: .module),
            SyncServerError.weakKDF: String(localized: "The server's security settings are too weak.", bundle: .module),
            SyncServerError.rateLimited: String(localized: "Too many attempts. Try again in a moment.", bundle: .module),
            SyncServerError.unsupportedClient: String(
                localized: "This version of Matcha is too old for this server. Update Matcha.",
                bundle: .module,
            ),
            SyncServerError.quotaExceeded: String(localized: "The account's space is full.", bundle: .module),
            SyncServerError.unavailable: String(localized: "The server is under maintenance. Try again later.", bundle: .module),
            SyncServerError.deviceRevoked: String(localized: "This Mac was disconnected from sync.", bundle: .module),
            SyncServerError.accountDeleted: String(localized: "This sync account was deleted from another device.", bundle: .module),
            SyncServerError.invalidToken: String(localized: "Sign in again to keep syncing.", bundle: .module),
            SyncServerError.tokenExpired: String(localized: "Sign in again to keep syncing.", bundle: .module),
        ]
    }

    private static func message(for error: SyncClientError) -> String {
        switch error {
        case .notASyncServer: String(localized: "No Matcha sync server answers at this address.", bundle: .module)
        case .unreadableAnswer: String(localized: "The server's answer couldn't be read.", bundle: .module)
        case .signedOut: String(localized: "Sign in again to keep syncing.", bundle: .module)
        case .accountKeyUnreadable:
            String(
                localized: "The account's key couldn't be opened. Check the password or the recovery key.",
                bundle: .module,
            )
        case .keychain: String(localized: "The keychain refused access. Unlock it, then try again.", bundle: .module)
        case .vaultEnvelopeUnreadable:
            String(
                localized: "The vault of this account doesn't open: its key on the server was replaced.",
                bundle: .module,
            )
        }
    }

    /// Only weak parameters blame the server; a key that doesn't open is the password's or the recovery key's.
    private static func message(for error: SyncCryptoError) -> String {
        switch error {
        case .passwordTooShort: String(localized: "The password must have at least 12 characters.", bundle: .module)
        case .weakKDF: String(localized: "The server's security settings are too weak.", bundle: .module)
        case .unreadable, .invalidRecoveryKey: message(for: SyncClientError.accountKeyUnreadable)
        case .keyDerivationFailed: String(localized: "Sync failed.", bundle: .module, comment: "Settings > Sync: unknown error")
        }
    }

    /// Certificates macOS doesn't trust: no exception, the message says why (`SYNC.md` § 4.1).
    private static let certificateErrors: Set<URLError.Code> = [
        .serverCertificateUntrusted, .serverCertificateHasBadDate, .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid,
        .secureConnectionFailed,
    ]

    private static func message(for error: URLError) -> String {
        if certificateErrors.contains(error.code) {
            return String(localized: """
            The server's certificate isn't trusted by this Mac. Use a certificate macOS trusts: a public one (Let's \
            Encrypt), one from a private network (Tailscale), or your own authority installed in Keychain Access.
            """, bundle: .module)
        }
        if error.code == .appTransportSecurityRequiresSecureConnection {
            return String(localized: "The address must start with https://. Only this Mac's own server can use http://.", bundle: .module)
        }
        return String(localized: "The server can't be reached. Check the address and the connection.", bundle: .module)
    }
}
