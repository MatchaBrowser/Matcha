import CoreGraphics
import Foundation
import Security

/// What a page reports to its tab (`BrowserPage.observeState`): each property is given once at the start, then again at
/// each change of its value.
public nonisolated enum BrowserPageProperty: CaseIterable, Sendable {
    case title
    case url
    case isLoading
    case estimatedProgress
    case canGoBack
    case canGoForward
    case hasOnlySecureContent
}

/// A page of the engine, owned by its tab (`BrowserTab`): what the core asks of it and reads from it. WebKit's is
/// the tab's web view (`BrowserWebView+BrowserPage`); the interface shows it through the engine's own view.
public protocol BrowserPage: ScriptablePage {
    // MARK: State

    /// Address of the page: that of a load as soon as it starts (review TR1: what is shown reads the tab's
    /// `displayedURL`).
    var url: URL? { get }
    var title: String? { get }
    var isLoading: Bool { get }
    var estimatedProgress: Double { get }
    var canGoBack: Bool { get }
    var canGoForward: Bool { get }
    /// Everything the displayed page loaded came encrypted.
    var hasOnlySecureContent: Bool { get }
    /// Certificate chain of the displayed page's connection, with its evaluation.
    var serverTrust: SecTrust? { get }
    /// Address of the current entry of the back/forward history: the displayed document, never a load in progress;
    /// nil without history.
    var currentHistoryURL: URL? { get }
    /// Calls `handler` with each property now, then at each change, as long as the returned object is kept.
    func observeState(_ handler: @escaping @MainActor @Sendable (BrowserPageProperty) -> Void) -> AnyObject

    /// What the next pages of this one are made from: same profile, same settings.
    var pageConfiguration: any BrowserPageConfiguration { get }
    /// Hands what the page asks or reports to `events`; nil detaches it.
    func attach(_ events: (any BrowserPageEvents)?)
    /// Where the page's scripts and their recipients are hooked (its profile's configuration, shared by the pages made
    /// from it).
    var pageScripts: any PageScriptInstalling { get }
    /// True if the page loads `scheme` itself (the engine, or a handler of the app), without another app.
    func handlesScheme(_ scheme: String) -> Bool

    // MARK: Navigation

    func loadAddress(_ url: URL)
    /// A local file, reading what `readAccess` covers (`FileReadAccess`).
    func loadFile(_ url: URL, readAccess: URL)
    func navigateBack()
    func navigateForward()
    /// False if there is nothing to reload (no document yet).
    @discardableResult
    func reloadPage() -> Bool
    /// Reloads without the cache.
    func reloadPageFromOrigin()
    func stopLoading()
    /// The navigation state to restore (back/forward history, scrolling): the engine's own format, read back only by
    /// the same engine; nil if it can't be read.
    var navigationState: Data? { get set }

    // MARK: The window's view

    /// Point from which a Peek opened by this page grows: the pointer, as fractions of the page (origin at the top
    /// left); the center when not known.
    var peekOpeningPoint: CGPoint { get }
    /// The page's view (the platform's view object: `NSView` on the Mac), which the interface puts in its windows;
    /// it belongs to the page and is the same for its whole life.
    var platformView: AnyObject { get }
    /// The window showing the page (the platform's window object); nil when it is in none.
    var hostWindow: AnyObject? { get }
    /// Translation sessions of the window showing the page (task 9.3); nil: it can't translate.
    var translationHost: (any PageTranslationHosting)? { get }
    /// The context menu choice the window about to open must follow, if `request` matches it; forgotten once taken.
    func takePageMenuIntent(for request: PageMenuWindowRequest, at date: Date) -> PageMenuIntent?

    // MARK: Zoom, sound, find, capture

    /// Zoom of the page (1 = 100%), not the pinch's.
    var zoom: Double { get set }
    /// Stops every media of the page for good: it can't play again (page released, possibly kept alive elsewhere).
    func suspendAllMedia()
    /// Pauses every media of the page; the page or the user may play again.
    func pauseAllMedia(then completion: @escaping @MainActor @Sendable () -> Void)
    /// Finds `text` from the selection (case insensitive, wrapping): the match becomes the selection and the page
    /// scrolls to it. True if there is a match.
    func find(_ text: String, backwards: Bool) async throws -> Bool
    /// Deselects the match, in a world the page can't modify.
    func clearFindSelection()
    /// Size of the page's view, in points; zero for a page never shown (opened in the background).
    var visibleSize: CGSize { get }
    /// The visible part of the page, without waiting for a screen update (a hidden tab's page is in no window); nil if
    /// it can't be captured.
    func snapshotVisible(then completion: @escaping @MainActor @Sendable (CGImage?) -> Void)
    /// Whether a media element of the page plays (paused or none: false); WebKit counts one loaded and not paused.
    func isPlayingMedia(then completion: @escaping @MainActor @Sendable (Bool) -> Void)
    /// The page uses the camera or the microphone.
    var isCapturingMedia: Bool { get }
    /// The whole page, in one PDF page.
    func pdfData() async throws -> Data
}
