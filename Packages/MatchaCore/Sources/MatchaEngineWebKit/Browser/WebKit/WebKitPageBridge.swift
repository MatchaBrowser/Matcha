import MatchaCore
import MatchaMac
import OSLog
import WebKit

/// WebKit's navigation and UI delegate of a page (`BrowserWebView`, which keeps it): each call is handed to the page's
/// events (`BrowserPageEvents`), in the engine contract's terms. Without events (page detached), WebKit's defaults.
public final class WebKitPageBridge: NSObject {
    public weak var events: (any BrowserPageEvents)?

    public init(events: (any BrowserPageEvents)? = nil) {
        self.events = events
    }

    /// The page and its events; nil for a web view that isn't one of the app's pages.
    private func target(_ webView: WKWebView) -> (any BrowserPage, any BrowserPageEvents)? {
        guard let page = webView as? any BrowserPage, let events else {
            return nil
        }
        return (page, events)
    }

    public static func kinds(of type: WKMediaCaptureType) -> Set<SitePermissionKind> {
        switch type {
        case .camera:
            [.camera]
        case .microphone:
            [.microphone]
        case .cameraAndMicrophone:
            [.camera, .microphone]
        @unknown default:
            // Unknown type: refused (empty request).
            []
        }
    }
}

extension WebKitPageBridge: WKNavigationDelegate {
    public func webView(_ webView: WKWebView, didCommit _: WKNavigation!) {
        if let (page, events) = target(webView) {
            events.pageDidCommit(page)
        }
    }

    public func webView(_ webView: WKWebView, didFinish _: WKNavigation!) {
        if let (page, events) = target(webView) {
            events.pageDidFinish(page)
        }
    }

    public func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void,
    ) {
        guard let (page, events) = target(webView) else {
            decisionHandler(.allow)
            return
        }
        events.page(page, decidePolicyFor: PageNavigationAction(navigationAction)) { decision in
            switch decision {
            case .allow: decisionHandler(.allow)
            case .cancel: decisionHandler(.cancel)
            case .download: decisionHandler(.download)
            }
        }
    }

    public func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationResponsePolicy) -> Void,
    ) {
        guard let (page, events) = target(webView) else {
            decisionHandler(.allow)
            return
        }
        events.page(page, decidePolicyFor: PageNavigationResponse(navigationResponse)) { decision in
            switch decision {
            case .allow: decisionHandler(.allow)
            case .cancel: decisionHandler(.cancel)
            case .download: decisionHandler(.download)
            }
        }
    }

    public func webView(_ webView: WKWebView, navigationAction _: WKNavigationAction, didBecome download: WKDownload) {
        start(download, in: webView)
    }

    public func webView(_ webView: WKWebView, navigationResponse _: WKNavigationResponse, didBecome download: WKDownload) {
        start(download, in: webView)
    }

    private func start(_ download: WKDownload, in webView: WKWebView) {
        guard let (page, events) = target(webView) else {
            download.cancel(nil)
            return
        }
        events.page(page, didStart: download)
    }

    public func webView(_ webView: WKWebView, didFailProvisionalNavigation _: WKNavigation!, withError error: any Error) {
        if let (page, events) = target(webView) {
            events.page(page, didFailProvisionalNavigationWith: error)
        }
    }

    public func webView(_ webView: WKWebView, didFail _: WKNavigation!, withError error: any Error) {
        if let (page, events) = target(webView) {
            events.page(page, didFailNavigationWith: error)
        }
    }

    public func webView(
        _ webView: WKWebView,
        respondTo challenge: URLAuthenticationChallenge,
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        guard let (page, events) = target(webView) else {
            return (.performDefaultHandling, nil)
        }
        return await events.page(page, respondTo: challenge)
    }

    public func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard let (page, events) = target(webView) else {
            Logger.browser.notice("Process of an unknown page terminated")
            return
        }
        events.pageProcessDidTerminate(page)
    }
}

extension WebKitPageBridge: WKUIDelegate {
    /// The new page has its own content controller (blocker, task 6.2), not that of the originating page.
    public func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures,
    ) -> WKWebView? {
        guard let (page, events) = target(webView) else {
            return nil
        }
        WebConfigurationFactory.giveOwnContentController(to: configuration)
        let action = PageNavigationAction(navigationAction)
        let opened = events.page(page, requestsWindowWith: configuration, for: action, features: PopupWindowFeatures(windowFeatures))
        return opened as? WKWebView
    }

    public func webViewDidClose(_ webView: WKWebView) {
        if let (page, events) = target(webView) {
            events.pageDidRequestClose(page)
        }
    }

    public func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
    ) async {
        if let (page, events) = target(webView) {
            _ = await events.page(page, showDialog: .alert, message: message, from: PageFrame(frame))
        }
    }

    public func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
    ) async -> Bool {
        guard let (page, events) = target(webView) else {
            return false
        }
        return await events.page(page, showDialog: .confirm, message: message, from: PageFrame(frame))?.isConfirmed ?? false
    }

    public func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
    ) async -> String? {
        guard let (page, events) = target(webView) else {
            return nil
        }
        let kind = PageDialog.Kind.prompt(defaultText: defaultText ?? "")
        let answer = await events.page(page, showDialog: kind, message: prompt, from: PageFrame(frame))
        return answer?.isConfirmed == true ? answer?.text ?? "" : nil
    }

    public func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
    ) async -> [URL]? {
        guard let (page, events) = target(webView) else {
            return nil
        }
        return await events.page(
            page,
            chooseFilesAllowingMultiple: parameters.allowsMultipleSelection,
            directories: parameters.allowsDirectories,
            from: PageFrame(frame),
        )
    }

    /// `origin` is that of the main page (WebKit header: “The origin of the page”), `frame` the frame whose script
    /// makes the request.
    public func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void,
    ) {
        guard let (page, events) = target(webView) else {
            decisionHandler(.deny)
            return
        }
        events.page(page, requestsMedia: Self.kinds(of: type), origin: FrameOrigin(origin), from: PageFrame(frame)) {
            decisionHandler($0 ? .grant : .deny)
        }
    }
}
