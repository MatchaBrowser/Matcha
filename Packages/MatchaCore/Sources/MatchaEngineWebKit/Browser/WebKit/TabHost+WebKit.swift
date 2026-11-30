import MatchaCore
import MatchaMac
import WebKit

/// The pages of a host found from their web view, for WebKit's delegates (`NavigationCoordinator`).
public extension TabHost {
    /// Tab, or page outside the sidebar, that owns `webView`.
    func page(for webView: WKWebView) -> BrowserTab? {
        (webView as? any BrowserPage).flatMap { page(showing: $0) }
    }

    /// Permission decisions of the profile of `webView`'s page; nil for a web view of no page of this host.
    func sitePermissions(for webView: WKWebView) -> SitePermissionScope? {
        page(for: webView).flatMap { sitePermissions(for: $0) }
    }

    /// History of `webView`'s page; nil for a web view of no page of this host.
    func historyScope(for webView: WKWebView) -> HistoryScope? {
        page(for: webView).flatMap { historyScope(for: $0) }
    }
}
