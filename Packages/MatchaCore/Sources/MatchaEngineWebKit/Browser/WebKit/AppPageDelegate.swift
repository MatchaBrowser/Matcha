import Foundation
import MatchaCore
import MatchaMac
import WebKit

/// WebKit's side of a page of the app's own (`BrowserEngine.makeAppPage`): its page as the only navigation of its main
/// frame; activated links and `window.open` handed to the app, any other address refused; the page's process that
/// stops. Its web view keeps it; it holds the events weakly.
public final class AppPageDelegate: NSObject, WKNavigationDelegate, WKUIDelegate {
    private let content: any AppPageContent
    private weak var events: (any AppPageEvents)?

    public init(content: any AppPageContent, events: any AppPageEvents) {
        self.content = content
        self.events = events
    }

    public func webView(_: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else {
            return .cancel
        }
        if navigationAction.targetFrame?.isMainFrame == true, content.isPage(url) {
            return .allow
        }
        if navigationAction.navigationType == .linkActivated {
            events?.appPage(wantsToOpen: url)
        }
        return .cancel
    }

    public func webView(
        _: WKWebView,
        createWebViewWith _: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures _: WKWindowFeatures,
    ) -> WKWebView? {
        if let url = navigationAction.request.url {
            events?.appPage(wantsToOpen: url)
        }
        return nil
    }

    public func webViewWebContentProcessDidTerminate(_: WKWebView) {
        events?.appPageProcessDidTerminate()
    }
}
