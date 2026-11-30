import Foundation

/// Page that opened a sign-in window (task 5.8), recorded at opening: its host and its tab (where the sign-in window's
/// ⌘-click links and size-less windows go), its page (never suspended while the window is open, otherwise
/// `window.opener` would lose it: task 5.6), its window (above which the sign-in window stays), and what follows
/// its profile: permission decisions and history. The references are weak: the originating page can close before
/// the sign-in window, which then stays open.
@MainActor
public struct PopupOpener {
    public private(set) weak var host: (any TabHost)?
    public private(set) weak var page: BrowserTab?
    /// The platform's window object.
    public private(set) weak var window: AnyObject?
    public let sitePermissions: SitePermissionScope?
    public let history: HistoryScope?

    public init(host: any TabHost, page: BrowserTab) {
        self.host = host
        self.page = page
        window = page.webPage?.hostWindow
        sitePermissions = host.sitePermissions(for: page)
        history = host.historyScope(for: page)
    }

    /// Host and tab of the originating page, if it still shows it (tab open, peek or mini window not closed).
    public var liveSource: (host: any TabHost, page: BrowserTab)? {
        guard let host, let page, let webPage = page.webPage, host.page(showing: webPage) === page else {
            return nil
        }
        return (host, page)
    }
}
