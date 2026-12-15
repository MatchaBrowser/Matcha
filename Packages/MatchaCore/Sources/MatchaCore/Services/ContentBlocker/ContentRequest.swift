/// A request of a page, as an engine asks the blocker about it (`BrowserEngineCapabilities.ContentBlocking.requestFilter`).
public nonisolated struct ContentRequest: Equatable, Sendable {
    /// What it loads, named as in the rules (`resource-type`).
    public enum Kind: String, Sendable {
        case document, image, script, font, media, fetch, ping, other
        case styleSheet = "style-sheet"
    }

    public let url: String
    /// The page's main document, whichever frame asks.
    public let documentURL: String
    public let kind: Kind
    /// Asked by the main frame; false in a frame of the page, its own document included.
    public let isInMainFrame: Bool

    public init(url: String, documentURL: String, kind: Kind, isInMainFrame: Bool) {
        self.url = url
        self.documentURL = documentURL
        self.kind = kind
        self.isInMainFrame = isInMainFrame
    }
}
