import MatchaCore
import MatchaMac
import WebKit

/// The tab's web view is its page (`BrowserPage`).
extension BrowserWebView: BrowserPage {
    public var currentHistoryURL: URL? {
        backForwardList.currentItem?.url
    }

    public var pageConfiguration: any BrowserPageConfiguration {
        configuration
    }

    public var navigationState: Data? {
        get { interactionState as? Data }
        set { interactionState = newValue }
    }

    public var zoom: Double {
        get { Double(pageZoom) }
        set { pageZoom = CGFloat(newValue) }
    }

    /// KVO, which WebKit sends on the main thread.
    public func observeState(_ handler: @escaping @MainActor @Sendable (BrowserPageProperty) -> Void) -> AnyObject {
        func watch(_ keyPath: KeyPath<BrowserWebView, some Any>, _ property: BrowserPageProperty) -> NSKeyValueObservation {
            observe(keyPath, options: .initial) { _, _ in
                MainActor.assumeIsolated { handler(property) }
            }
        }
        return [
            watch(\.title, .title),
            watch(\.url, .url),
            watch(\.isLoading, .isLoading),
            watch(\.estimatedProgress, .estimatedProgress),
            watch(\.canGoBack, .canGoBack),
            watch(\.canGoForward, .canGoForward),
            watch(\.hasOnlySecureContent, .hasOnlySecureContent),
        ] as NSArray
    }

    public func attach(_ events: (any BrowserPageEvents)?) {
        pageBridge.events = events
        navigationDelegate = events == nil ? nil : pageBridge
        uiDelegate = events == nil ? nil : pageBridge
        pageMenuDelegate = events as? any PageMenuDelegate
    }

    public var pageScripts: any PageScriptInstalling {
        configuration.userContentController
    }

    /// Extension pages (`webkit-extension:`, task 6.3) are served by WebKit without a visible handler: never handed to
    /// another app (WebKit itself refuses to load them in a view that is not their extension's).
    public func handlesScheme(_ scheme: String) -> Bool {
        WKWebView.handlesURLScheme(scheme) || configuration.urlSchemeHandler(forURLScheme: scheme) != nil
            || scheme == ExtensionManager.scheme
    }

    public var peekOpeningPoint: CGPoint {
        pointerPeekPoint
    }

    public func takePageMenuIntent(for request: PageMenuWindowRequest, at date: Date) -> PageMenuIntent? {
        pageMenuIntent.take(for: request, at: date)
    }

    public func loadAddress(_ url: URL) {
        load(URLRequest(url: url))
    }

    public func loadFile(_ url: URL, readAccess: URL) {
        loadFileURL(url, allowingReadAccessTo: readAccess)
    }

    public func navigateBack() {
        goBack()
    }

    public func navigateForward() {
        goForward()
    }

    public func reloadPage() -> Bool {
        reload() != nil
    }

    public func reloadPageFromOrigin() {
        reloadFromOrigin()
    }

    public func suspendAllMedia() {
        setAllMediaPlaybackSuspended(true, completionHandler: nil)
    }

    public func pauseAllMedia(then completion: @escaping @MainActor @Sendable () -> Void) {
        pauseAllMediaPlayback(completionHandler: completion)
    }

    public func find(_ text: String, backwards: Bool) async throws -> Bool {
        let configuration = WKFindConfiguration()
        configuration.backwards = backwards
        configuration.caseSensitive = false
        configuration.wraps = true
        return try await find(text, configuration: configuration).matchFound
    }

    public func clearFindSelection() {
        evaluateJavaScript(BrowserTab.deselectScript, in: nil, in: .defaultClient)
    }

    public var platformView: AnyObject {
        self
    }

    public var hostWindow: AnyObject? {
        window
    }

    public var visibleSize: CGSize {
        bounds.size
    }

    public func snapshotVisible(then completion: @escaping @MainActor @Sendable (CGImage?) -> Void) {
        let configuration = WKSnapshotConfiguration()
        configuration.afterScreenUpdates = false
        takeSnapshotImage(with: configuration, completion: completion)
    }

    public func isPlayingMedia(then completion: @escaping @MainActor @Sendable (Bool) -> Void) {
        requestMediaPlaybackState { completion($0 == .playing) }
    }

    public var isCapturingMedia: Bool {
        cameraCaptureState != .none || microphoneCaptureState != .none
    }

    public func pdfData() async throws -> Data {
        try await pdf(configuration: WKPDFConfiguration())
    }
}

extension BrowserWebView: EnginePageView {}
