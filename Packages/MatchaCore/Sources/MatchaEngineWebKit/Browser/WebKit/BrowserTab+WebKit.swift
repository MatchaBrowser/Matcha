import MatchaCore
import MatchaMac
import WebKit

/// The tab's page as WebKit's web view and configuration, for the interface and the parts of the core still to move
/// behind the engine contract. Every page of this app is a WebKit page.
public extension BrowserTab {
    /// The tab's web view; nil when it is unloaded.
    var webView: WKWebView? {
        webPage as? WKWebView
    }

    /// Configuration of the tab's web views.
    var configuration: WKWebViewConfiguration {
        guard let configuration = pageConfiguration as? WKWebViewConfiguration else {
            preconditionFailure("A tab of another engine")
        }
        return configuration
    }

    /// The tab's web view, created if needed (`makePageIfNeeded`).
    @discardableResult
    func makeWebViewIfNeeded() -> WKWebView {
        guard let webView = makePageIfNeeded() as? WKWebView else {
            preconditionFailure("A page of another engine")
        }
        return webView
    }
}
