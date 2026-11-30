import Foundation
import MatchaCore
import MatchaMac
import WebKit

/// Extension ready to install, waiting for the user's approval (permissions screen, task 6.4).
public struct ExtensionInstallCandidate: Identifiable {
    public enum Source {
        /// Chosen file or folder: unpacked into `staging`, manifest in `root`.
        case package(root: URL, staging: URL, fileName: String)
        /// Safari extension of an app, loaded in place.
        case appExtension(SafariAppExtension)
    }

    /// What installing it does to the installed extensions (audit E1).
    public enum Mode: Equatable {
        /// Another extension, under an identifier of its own.
        case new
        /// The same extension, from the same verified publisher (or the same app): it replaces the installed version
        /// and keeps its data and decisions.
        case update(previousVersion: String?)
        /// Same name as an installed extension, without proof that it comes from the same developer: it replaces
        /// that one, whose data is erased.
        case replacement(identifier: String, previousVersion: String?)
    }

    /// Where it installs: the installed extension's identifier for an update, a new one otherwise.
    public let identifier: String
    public let webExtension: WKWebExtension
    public let source: Source
    public let mode: Mode
    /// Publisher proven by the file's signature (`CRXSignature`); nil if it can't be proven.
    public var publisher: String?
    /// For an app's Safari extension: its signed identity, read once, off the main thread (review EX7).
    public var appExtensionIdentity: String?
    /// For an update: what the installed version couldn't do, and whether it had private windows.
    public var addedSummary: [ExtensionPermissionSummary.Line] = []
    public var allowedPrivateWindows = false

    public init(
        identifier: String,
        webExtension: WKWebExtension,
        source: Source,
        mode: Mode,
        publisher: String? = nil,
        appExtensionIdentity: String? = nil,
        addedSummary: [ExtensionPermissionSummary.Line] = [],
        allowedPrivateWindows: Bool = false,
    ) {
        self.identifier = identifier
        self.webExtension = webExtension
        self.source = source
        self.mode = mode
        self.publisher = publisher
        self.appExtensionIdentity = appExtensionIdentity
        self.addedSummary = addedSummary
        self.allowedPrivateWindows = allowedPrivateWindows
    }

    public var id: String {
        identifier
    }

    public var isUpdate: Bool {
        if case .update = mode {
            return true
        }
        return false
    }

    /// What the extension will be able to do, for the permissions screen.
    public var summary: [ExtensionPermissionSummary.Line] {
        Self.summary(of: webExtension)
    }

    public static func summary(
        of webExtension: WKWebExtension,
        minus previous: WKWebExtension? = nil,
    ) -> [ExtensionPermissionSummary.Line] {
        let permissions = Set(webExtension.requestedPermissions.map(\.rawValue))
            .subtracting(previous.map { Set($0.requestedPermissions.map(\.rawValue)) } ?? [])
        let previousPatterns = Set(previous?.requestedPermissionMatchPatterns.map(\.string) ?? [])
        let patterns = webExtension.requestedPermissionMatchPatterns.filter { !previousPatterns.contains($0.string) }
        return ExtensionPermissionSummary.lines(
            permissions: permissions,
            hosts: patterns.filter { $0.scheme != "file" }.map { $0.matchesAllHosts ? nil : $0.host },
            readsLocalFiles: patterns.contains { $0.scheme == "file" || $0.matchesAllURLs },
        )
    }
}
