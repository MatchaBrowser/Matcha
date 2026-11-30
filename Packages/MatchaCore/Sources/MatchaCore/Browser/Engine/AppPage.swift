import Foundation

/// A file of a page of the app's own, as the engine serves it.
public nonisolated struct AppPageResource: Sendable {
    public let data: Data
    /// HTTP headers of the answer (type, security policy).
    public let headers: [String: String]

    public init(
        data: Data,
        headers: [String: String],
    ) {
        self.data = data
        self.headers = headers
    }
}

/// The resources of a page of the app's own (the notes editor, task 12.2), served by the engine under their own
/// scheme: nothing else is reachable there.
public protocol AppPageContent: Sendable {
    var scheme: String { get }
    /// The page itself, the only navigation of its main frame.
    var pageAddress: URL { get }
    func isPage(_ url: URL) -> Bool
    /// What the engine answers for `url`; nil fails the load.
    func resource(for url: URL) -> AppPageResource?
}

/// What a page of the app's own asks: it never leaves its page, and never opens a window itself.
public protocol AppPageEvents: AnyObject {
    /// A link the user activated, or a window the page asks for (`window.open`): the app decides.
    func appPage(wantsToOpen url: URL)
    /// The page's process ended.
    func appPageProcessDidTerminate()
}
