import CoreGraphics
import Foundation
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared

/// Sign-in window pages as seen by the navigation delegate (`NavigationCoordinator`):
/// - site permissions and history: those of the originating page (its profile; nothing in a private window);
/// - downloads: in the session's list; a window that displayed nothing before downloading closes;
/// - ⌘-click, middle click, `target=_blank`, `window.open` without size, “… in New Tab” from the context menu
///   (task 5.9): as from the originating page (a tab of its window, or a mini window), as long as it is open;
///   otherwise another sign-in window, from the same profile;
/// - `window.open` with a size: another sign-in window, above this one (`NavigationCoordinator`);
/// - no peek: a Shift-click stays a click (`NavigationSource.other`), no “Open Link in Peek”;
/// - `window.close()`: the window closes;
/// - page process stopped (task 5.7): the page is visible as long as its window is open, it reloads.
extension PopupWindowManager: TabHost {
    func page(showing webPage: any BrowserPage) -> BrowserTab? {
        windows.first { $0.tab.webPage === webPage }?.tab
    }

    func navigationSource(of _: BrowserTab) -> NavigationSource {
        .other
    }

    func isFavoriteOrPinned(_: BrowserTab) -> Bool {
        false
    }

    func openLink(_ url: URL, configuration: any BrowserPageConfiguration, from page: BrowserTab, inBackground: Bool) {
        guard let controller = window(for: page) else {
            return
        }
        if let source = controller.opener.liveSource {
            source.host.openLink(url, configuration: configuration, from: source.page, inBackground: inBackground)
            return
        }
        let tab = BrowserTab(configuration: configuration, openerID: controller.tab.id)
        show(tab, features: PopupWindowFeatures(), opener: PopupOpener(host: self, page: page)).tab.load(
            url,
            from: controller.tab.documentURL,
        )
    }

    func openWindow(configuration: any BrowserPageConfiguration, from page: BrowserTab, inBackground: Bool) -> (any BrowserPage)? {
        guard let controller = window(for: page) else {
            return nil
        }
        if let source = controller.opener.liveSource {
            return source.host.openWindow(configuration: configuration, from: source.page, inBackground: inBackground)
        }
        return open(configuration: configuration, features: PopupWindowFeatures(), opener: PopupOpener(host: self, page: page))
    }

    /// No peek in a sign-in window: refused, the link proceeds in place.
    func openInPeek(_: URL, from _: BrowserTab, openingPoint _: CGPoint) -> Bool {
        false
    }

    func closePage(_ page: BrowserTab) {
        window(for: page)?.close()
    }

    /// A window that only downloads (no page displayed before) would stay empty: it closes, as in Safari, on the
    /// next turn of the main run loop (the engine first finishes notifying the delegate). The download continues: it
    /// outlives the page that started it (verified in 5.6, and by the tests).
    func downloadDidStart(in page: BrowserTab) {
        guard let controller = window(for: page), page.webPage?.currentHistoryURL == nil else {
            return
        }
        Task { [weak controller] in
            controller?.close()
        }
    }

    func sitePermissions(for page: BrowserTab) -> SitePermissionScope? {
        window(for: page)?.opener.sitePermissions
    }

    func historyScope(for page: BrowserTab) -> HistoryScope? {
        window(for: page)?.opener.history
    }

    /// Window open, even in the background (like a mini window).
    func isVisible(_ page: BrowserTab) -> Bool {
        window(for: page) != nil
    }

    /// A sign-in window that opens another one giving its size: one more, above it.
    var popupWindows: (any PopupWindowHosting)? {
        self
    }
}
