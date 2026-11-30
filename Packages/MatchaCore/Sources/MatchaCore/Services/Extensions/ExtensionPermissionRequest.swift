import Foundation

/// Request from a running extension (`permissions.request()`, task 6.3): permissions (“tabs”, “cookies”…), websites
/// (address patterns or addresses) or access to all websites. Pure type, described for the alert of
/// `ExtensionPermissionAlert` (`ExtensionPermissionSummary`, the same sentences as the permissions screen).
public nonisolated struct ExtensionPermissionRequest: Equatable, Sendable {
    /// Name of the extension (its display name, otherwise its identifier).
    public var extensionName: String
    /// Requested permissions, sorted.
    public var permissions: [String] = []
    /// Requested websites (host or pattern), sorted, without duplicates.
    public var websites: [String] = []
    /// The request covers all websites (`<all_urls>`, `*://*/*`).
    public var allWebsites = false

    /// Permission request.
    public init(extensionName: String, permissions: some Sequence<String>) {
        self.extensionName = extensionName
        self.permissions = Set(permissions).sorted()
    }

    /// Website request: patterns (`string` of each pattern) and whether one of them covers all websites.
    public init(extensionName: String, matchPatterns: some Sequence<String>, includesAllWebsites: Bool) {
        self.extensionName = extensionName
        websites = Set(matchPatterns).sorted()
        allWebsites = includesAllWebsites
    }

    /// Request for access to addresses: their hosts (otherwise the whole address, for a local file).
    public init(extensionName: String, urls: some Sequence<URL>) {
        self.extensionName = extensionName
        websites = Set(urls.map { $0.host() ?? $0.absoluteString }).sorted()
    }

    /// Nothing to request: the answer is empty, without showing anything.
    public var isEmpty: Bool {
        permissions.isEmpty && websites.isEmpty && !allWebsites
    }
}
