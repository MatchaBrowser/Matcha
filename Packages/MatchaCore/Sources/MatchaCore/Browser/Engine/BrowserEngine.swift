import Foundation

/// What an engine offers beyond what every engine must (the contract): the app leaves out what its engine can't do.
public nonisolated struct BrowserEngineCapabilities: Equatable, Sendable {
    /// Web extensions (`WKWebExtension` for WebKit, task 14.8).
    public var webExtensions: Bool
    /// Format of the blocker's rules it compiles; nil: no blocker (task 6.2).
    public var contentRuleFormat: ContentRuleFormat?

    public init(
        webExtensions: Bool,
        contentRuleFormat: ContentRuleFormat? = nil,
    ) {
        self.webExtensions = webExtensions
        self.contentRuleFormat = contentRuleFormat
    }
}

/// An engine (WebKit, and later others): makes the profiles (each one's website data) and what the pages of a profile
/// are made from (the app's scripts and schemes, the engine's settings). One for the app, chosen in `AppEnvironment`;
/// the tests make theirs.
public protocol BrowserEngine: AnyObject {
    var capabilities: BrowserEngineCapabilities { get }
    /// The data of profile `id`, kept on disk; the session keeps one per identifier.
    func makeProfile(id: UUID) -> any BrowserProfile
    /// Data kept in memory only, forgotten with the profile (private window, tests).
    func makeEphemeralProfile() -> any BrowserProfile
    /// The engine's own data on disk, for a Space without a profile record.
    func defaultProfile() -> any BrowserProfile
    /// What the pages of `profile` are made from.
    func makeConfiguration(for profile: any BrowserProfile) -> any BrowserPageConfiguration
    /// Identifiers of the profiles whose data are on disk.
    func storedProfileIDs() async -> [UUID]
    /// Erases the data of profile `id` from disk; throws if a page still uses them.
    func removeStoredProfile(id: UUID) async throws
    /// A page of the app's own, showing `content` only: no website data, no network, no extension nor blocker, no
    /// window; `installScripts` hooks its scripts, `events` (kept weakly) receives what it asks.
    func makeAppPage(
        content: any AppPageContent,
        installScripts: (any PageScriptInstalling) -> Void,
        events: any AppPageEvents,
    ) -> any BrowserPage
}

/// The website data of a profile (cookies, storage, caches), on disk or in memory.
public protocol BrowserProfile: AnyObject {
    /// Kept on disk (false: private window, tests).
    var isPersistent: Bool { get }
    /// Erases the data of `host` and its subdomains, never another website's (`WebsiteDataMatcher`); returns the
    /// number of records erased.
    @discardableResult
    func removeData(forHost host: String) async -> Int
    /// Erases all its data.
    func removeAllData() async
}
