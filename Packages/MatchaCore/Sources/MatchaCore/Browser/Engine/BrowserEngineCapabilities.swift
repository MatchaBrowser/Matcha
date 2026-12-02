/// What an engine offers beyond what every engine must (the contract, task 15.0): the app leaves out what its engine
/// can't do. Each engine says all of it; none is assumed.
public nonisolated struct BrowserEngineCapabilities: Equatable, Sendable {
    /// Where the web extensions it runs come from.
    public enum ExtensionSource: Hashable, Sendable {
        /// Safari extensions shipped in a Mac app.
        case appExtension
        /// A package installed from a file: `.crx`, `.xpi`, `.zip` or an unpacked folder.
        case package
        /// The Chrome Web Store.
        case chromeWebStore
    }

    /// How its blocker works.
    public enum ContentBlocking: Equatable, Sendable {
        /// Lists of rules that the engine compiles, in this format (WebKit, task 6.2).
        case compiledRules(ContentRuleFormat)
        /// Each request is asked to the app, which allows or blocks it.
        case requestFilter
    }

    /// Empty: no web extensions (task 14.8).
    public var extensionSources: Set<ExtensionSource>
    /// Nil: no blocker.
    public var contentBlocking: ContentBlocking?
    /// Worlds of the app's own, out of the page's reach (WB2). Without them, the app's scripts that talk to it
    /// (`TabPageScripts`: sound, notifications, translation, the vault's filling) are left out.
    public var isolatedWorlds: Bool
    /// A Web Inspector for the pages (Settings > Advanced).
    public var webInspector: Bool
    /// A whole page as a PDF document (File > Export as PDF…).
    public var pdfExport: Bool
    /// Printing a page (File > Print…).
    public var printing: Bool
    /// Protected videos (Encrypted Media Extensions, streaming services).
    public var protectedMedia: Bool

    public init(
        extensionSources: Set<ExtensionSource>,
        contentBlocking: ContentBlocking?,
        isolatedWorlds: Bool,
        webInspector: Bool,
        pdfExport: Bool,
        printing: Bool,
        protectedMedia: Bool,
    ) {
        self.extensionSources = extensionSources
        self.contentBlocking = contentBlocking
        self.isolatedWorlds = isolatedWorlds
        self.webInspector = webInspector
        self.pdfExport = pdfExport
        self.printing = printing
        self.protectedMedia = protectedMedia
    }

    /// Web extensions of some kind.
    public var webExtensions: Bool {
        !extensionSources.isEmpty
    }

    /// Format of the blocker's rules it compiles; nil: no blocker, or one that filters requests.
    public var contentRuleFormat: ContentRuleFormat? {
        if case let .compiledRules(format) = contentBlocking {
            return format
        }
        return nil
    }
}
