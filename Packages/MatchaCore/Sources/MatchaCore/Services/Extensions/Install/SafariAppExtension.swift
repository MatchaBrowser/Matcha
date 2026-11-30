import Foundation

/// Safari extension of an installed app (task 6.4): an `.appex` at the `com.apple.Safari.web-extension` extension
/// point, with its `manifest.json`. Matcha loads it in place (`WKWebExtension(appExtensionBundle:)`): the app's updates
/// (App Store) update it.
public nonisolated struct SafariAppExtension: Equatable, Identifiable, Sendable {
    public let appURL: URL
    public let appName: String
    public let extensionURL: URL
    public let bundleIdentifier: String
    /// Name of the extension given by its manifest, otherwise that of the app (the name of the `.appex` is often
    /// generic: “Safari Extension”).
    public let displayName: String

    public init(
        appURL: URL,
        appName: String,
        extensionURL: URL,
        bundleIdentifier: String,
        displayName: String,
    ) {
        self.appURL = appURL
        self.appName = appName
        self.extensionURL = extensionURL
        self.bundleIdentifier = bundleIdentifier
        self.displayName = displayName
    }

    public var id: String {
        bundleIdentifier
    }
}
