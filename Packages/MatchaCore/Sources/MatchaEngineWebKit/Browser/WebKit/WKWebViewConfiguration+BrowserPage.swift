import MatchaCore
import MatchaMac
import WebKit

/// WebKit's configuration of a tab's pages.
extension WKWebViewConfiguration: BrowserPageConfiguration {
    public func forNewTab() -> any BrowserPageConfiguration {
        WebConfigurationFactory.pageConfiguration(from: self)
    }

    /// A tab's web view: swipes between pages and pinch to zoom.
    public func makePage() -> any BrowserPage {
        let webView = BrowserWebView(frame: .zero, configuration: self)
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsPinchZoom()
        return webView
    }

    public var profile: any BrowserProfile {
        websiteDataStore
    }

    /// The app's handlers, and the extension pages WebKit serves itself.
    public func servesScheme(_ scheme: String) -> Bool {
        urlSchemeHandler(forURLScheme: scheme) != nil || scheme == ExtensionManager.scheme
    }

    public func authorizeSourceViewer(_ url: URL) {
        PageSourceSchemeHandler.of(self)?.authorize(url, in: websiteDataStore)
    }
}
