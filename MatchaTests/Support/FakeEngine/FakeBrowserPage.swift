import CoreGraphics
import Foundation
import MatchaCore
import Security

/// The engine's handle on a frame of a fake page.
public final class FakeFrameHandle {}

/// A page of the fake engine: its address, title, loading and history change only when the test drives them
/// (`startNavigation`, `commit`, `finish`, `show`), and report as an engine does (`observeState`, its events). Its
/// scripts' messages come from `post`, with the frame that sends them.
@MainActor
public final class FakeBrowserPage: BrowserPage {
    public let scriptRecipients = PageScriptRecipients()
    public let configuration: FakePageConfiguration
    public private(set) var url: URL?
    public private(set) var title: String?
    public private(set) var isLoading = false
    public private(set) var estimatedProgress = 0.0
    public private(set) var hasOnlySecureContent = false
    public let serverTrust: SecTrust? = nil
    /// Back/forward history, and the current entry.
    public private(set) var history: [URL] = []
    public private(set) var historyIndex = -1
    /// Addresses and files the app asked to load.
    public private(set) var requestedLoads: [URL] = []
    public private(set) var reloads = 0
    public private(set) var isMediaSuspended = false
    public private(set) weak var events: (any BrowserPageEvents)?
    /// The calls of the app's functions: body, world, frame.
    public private(set) var scriptCalls: [FakeScriptCall] = []
    /// Answer of the app's functions; nil by default.
    public var scriptAnswer: @MainActor (String, [String: Any]) -> Any? = { _, _ in nil }
    public var findAnswer = false
    public var zoom = 1.0
    public var visibleSize = CGSize.zero
    public var playsMedia = false
    public var isCapturingMedia = false
    public var peekOpeningPoint = PeekLayout.center
    public weak var translationHost: (any PageTranslationHosting)?
    public var pageMenuIntent = PendingPageMenuIntent()
    public let mainFrameHandle = FakeFrameHandle()
    private var observers: [UUID: @MainActor @Sendable (BrowserPageProperty) -> Void] = [:]

    public init(configuration: FakePageConfiguration) {
        self.configuration = configuration
    }

    // MARK: State

    public var canGoBack: Bool {
        historyIndex > 0
    }

    public var canGoForward: Bool {
        historyIndex >= 0 && historyIndex < history.count - 1
    }

    public var currentHistoryURL: URL? {
        historyIndex >= 0 ? history[historyIndex] : nil
    }

    @MainActor
    private final class Observation {
        let stop: @MainActor () -> Void

        init(stop: @escaping @MainActor () -> Void) {
            self.stop = stop
        }

        isolated deinit {
            stop()
        }
    }

    public func observeState(_ handler: @escaping @MainActor @Sendable (BrowserPageProperty) -> Void) -> AnyObject {
        let id = UUID()
        observers[id] = handler
        BrowserPageProperty.allCases.forEach(handler)
        return Observation { [weak self] in self?.observers[id] = nil }
    }

    private func notify(_ properties: BrowserPageProperty...) {
        for property in properties {
            observers.values.forEach { $0(property) }
        }
    }

    public var pageConfiguration: any BrowserPageConfiguration {
        configuration
    }

    public func attach(_ events: (any BrowserPageEvents)?) {
        self.events = events
    }

    public var pageScripts: any PageScriptInstalling {
        configuration.scripts
    }

    public func handlesScheme(_ scheme: String) -> Bool {
        ["http", "https", "file", "about", "data", "blob"].contains(scheme) || configuration.servesScheme(scheme)
    }

    // MARK: Driven by the test

    /// A load starts: the address is the destination's at once (review TR1), the document is still the previous one.
    public func startNavigation(to url: URL) {
        self.url = url
        isLoading = true
        estimatedProgress = 0.1
        notify(.url, .isLoading, .estimatedProgress)
    }

    /// The new document is displayed: a new entry of the history, its title.
    public func commit(title: String? = nil) {
        guard let url else {
            return
        }
        history = Array(history.prefix(historyIndex + 1)) + [url]
        historyIndex = history.count - 1
        self.title = title
        hasOnlySecureContent = url.scheme == "https"
        notify(.title, .canGoBack, .canGoForward, .hasOnlySecureContent)
        events?.pageDidCommit(self)
    }

    /// The document finished loading.
    public func finish() {
        isLoading = false
        estimatedProgress = 1
        notify(.isLoading, .estimatedProgress)
        events?.pageDidFinish(self)
    }

    /// A load that fails before showing anything: the address goes back to the displayed document's.
    public func fail(_ error: any Error) {
        url = currentHistoryURL
        isLoading = false
        notify(.url, .isLoading)
        events?.page(self, didFailProvisionalNavigationWith: error)
    }

    /// Loads and shows `url` at once.
    public func show(_ url: URL, title: String? = nil) {
        startNavigation(to: url)
        commit(title: title)
        finish()
    }

    /// The frame of the displayed document: the main one, or a frame of `origin` inside it.
    public func frame(origin: FrameOrigin? = nil, isMainFrame: Bool = true, handle: AnyObject? = nil) -> PageFrame {
        let documentOrigin = currentHistoryURL.map {
            FrameOrigin(scheme: $0.scheme ?? "", host: $0.host() ?? "", port: $0.port ?? 0)
        }
        return PageFrame(
            isMainFrame: isMainFrame,
            origin: origin ?? documentOrigin ?? FrameOrigin(scheme: "", host: "", port: 0),
            url: isMainFrame ? currentHistoryURL : nil,
            handle: handle ?? (isMainFrame ? mainFrameHandle : FakeFrameHandle()),
        )
    }

    /// A script of `world`, in `frame` (the main one by default), posts `body` to the recipient `name`.
    public func post(
        _ body: Any,
        to name: String,
        from world: PageScript.World,
        in frame: PageFrame? = nil,
        reply: @escaping @MainActor @Sendable (Any?, String?) -> Void = { _, _ in },
    ) {
        let frame = frame ?? self.frame()
        configuration.scripts.post(
            body,
            to: name,
            from: world,
            message: { PageScriptMessage(body: $0, frame: frame, page: self) },
            reply: reply,
        )
    }

    // MARK: Navigation

    public func loadAddress(_ url: URL) {
        requestedLoads.append(url)
        startNavigation(to: url)
    }

    public func loadFile(_ url: URL, readAccess _: URL) {
        loadAddress(url)
    }

    public func navigateBack() {
        guard canGoBack else {
            return
        }
        historyIndex -= 1
        url = currentHistoryURL
        notify(.url, .canGoBack, .canGoForward)
        events?.pageDidCommit(self)
    }

    public func navigateForward() {
        guard canGoForward else {
            return
        }
        historyIndex += 1
        url = currentHistoryURL
        notify(.url, .canGoBack, .canGoForward)
        events?.pageDidCommit(self)
    }

    public func reloadPage() -> Bool {
        guard currentHistoryURL != nil else {
            return false
        }
        reloads += 1
        return true
    }

    public func reloadPageFromOrigin() {
        reloads += 1
    }

    public func stopLoading() {
        isLoading = false
        notify(.isLoading)
    }

    /// The history and its current entry, as JSON: only this engine reads it back.
    public var navigationState: Data? {
        get {
            try? JSONEncoder().encode(FakeNavigationState(history: history, index: historyIndex))
        }
        set {
            guard let newValue, let state = try? JSONDecoder().decode(FakeNavigationState.self, from: newValue),
                  state.index < state.history.count
            else {
                return
            }
            history = state.history
            historyIndex = state.index
            url = currentHistoryURL
            notify(.url, .canGoBack, .canGoForward)
        }
    }

    // MARK: The window's view

    /// Stands for the page's view: the fake engine shows nothing.
    public let platformView: AnyObject = FakeFrameHandle()

    public var hostWindow: AnyObject? {
        nil
    }

    public func takePageMenuIntent(for request: PageMenuWindowRequest, at date: Date) -> PageMenuIntent? {
        pageMenuIntent.take(for: request, at: date)
    }

    // MARK: Zoom, sound, find, capture

    public func suspendAllMedia() {
        isMediaSuspended = true
        playsMedia = false
    }

    public func pauseAllMedia(then completion: @escaping @MainActor @Sendable () -> Void) {
        playsMedia = false
        completion()
    }

    public func find(_: String, backwards _: Bool) async throws -> Bool {
        findAnswer
    }

    public func clearFindSelection() {}

    public func snapshotVisible(then completion: @escaping @MainActor @Sendable (CGImage?) -> Void) {
        completion(nil)
    }

    public func isPlayingMedia(then completion: @escaping @MainActor @Sendable (Bool) -> Void) {
        completion(playsMedia)
    }

    public func pdfData() async throws -> Data {
        Data("%PDF-fake".utf8)
    }

    // MARK: Scripts

    public func callScript(_ body: String, arguments: [String: Any], in frame: PageFrame?, world: ScriptWorld) async throws -> Any? {
        if let frame, !(frame.handle is FakeFrameHandle) {
            throw PageScriptError.foreignFrame
        }
        scriptCalls.append(FakeScriptCall(body: body, world: world, frame: frame))
        return scriptAnswer(body, arguments)
    }
}

/// A function of the app run in a fake page.
public struct FakeScriptCall {
    public let body: String
    public let world: ScriptWorld
    public let frame: PageFrame?
}

private struct FakeNavigationState: Codable {
    let history: [URL]
    let index: Int
}
