import CoreGraphics
import Foundation
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import OSLog

/// The mini windows' pages as seen by the navigation delegate (`NavigationCoordinator`):
/// - `target=_blank` and `window.open` without a size: a new mini window, created with the configuration provided
///   by WebKit (`window.opener` stays valid), same profile;
/// - `window.open` with a size (sign-in window, task 5.8): a small window above the mini window
///   (`PopupWindowManager` of the main session);
/// - ⌘-click, middle click, ⇧⌘-click, “… in New Tab” from the context menu (task 5.9): a background tab in the
///   target Space, the main window does not come to the front; without a Space of that profile, a new mini window
///   (never another profile's cookies);
/// - `window.close()`: the mini window closes;
/// - no Peek: a Shift-click stays a click (`NavigationSource.other`), no “Open Link in Peek”;
/// - downloads: in the main window's list;
/// - site permissions: decisions of the mini window's profile, banner in its page;
/// - history: visits kept for the mini window's profile, without a Space;
/// - page process terminated: the page is visible as long as its mini window is open, it reloads.
extension MiniWindowManager: TabHost {
    var faviconService: FaviconService {
        session.faviconService
    }

    /// Mini windows have no sidebar: their downloads go into the main window's list.
    var downloadScope: DownloadScope {
        .regular
    }

    func page(showing webPage: any BrowserPage) -> BrowserTab? {
        windows.first { $0.tab.webPage === webPage }?.tab
    }

    func navigationSource(of _: BrowserTab) -> NavigationSource {
        .other
    }

    func isFavoriteOrPinned(_: BrowserTab) -> Bool {
        false
    }

    func openLink(_ url: URL, configuration: any BrowserPageConfiguration, from page: BrowserTab, inBackground _: Bool) {
        let opener = window(for: page)
        let profileID = opener?.profileID ?? displayedSpace.record.profile?.id
        let space = defaultTarget(profileID: profileID)
        guard space.record.profile?.id == profileID else {
            // No Space of this profile left: the page opens alongside, in a mini window of the same profile.
            let controller = show(BrowserTab(configuration: configuration, openerID: opener?.tab.id), profileID: profileID)
            controller.tab.load(url, from: opener?.tab.documentURL ?? page.webPage?.currentHistoryURL)
            controller.showWebView()
            Logger.miniWindow.info("Mini window opened (\(Source.link.rawValue, privacy: .public))")
            return
        }
        space.tabManager.newTab(url: url, select: false, from: page.webPage?.url)
        Logger.miniWindow.info("Mini window link opened in the background in a Space")
    }

    /// A new mini window. In the background (context menu, task 5.9): a background tab of the target Space, like
    /// ⌘-click; without a Space of that profile, a mini window all the same.
    func openWindow(configuration: any BrowserPageConfiguration, from page: BrowserTab, inBackground: Bool) -> (any BrowserPage)? {
        let opener = window(for: page)
        let profileID = opener?.profileID ?? displayedSpace.record.profile?.id
        if inBackground {
            let space = defaultTarget(profileID: profileID)
            if space.record.profile?.id == profileID {
                Logger.miniWindow.info("Mini window link opened in the background in a Space")
                return space.tabManager.insertTab(configuration: configuration, after: nil, select: false).makePageIfNeeded()
            }
        }
        let controller = show(BrowserTab(configuration: configuration, openerID: opener?.tab.id), profileID: profileID)
        let newPage = controller.tab.makePageIfNeeded()
        controller.showWebView()
        Logger.miniWindow.info("Mini window opened (\(Source.page.rawValue, privacy: .public))")
        return newPage
    }

    /// No Peek in a mini window (never requested): refused, the link proceeds in place.
    func openInPeek(_: URL, from _: BrowserTab, openingPoint _: CGPoint) -> Bool {
        false
    }

    func closePage(_ page: BrowserTab) {
        window(for: page)?.close()
    }

    /// Mini window open, even in the background (like a minimized window for sleeping, task 5.6).
    func isVisible(_ page: BrowserTab) -> Bool {
        window(for: page) != nil
    }

    /// Per-site zoom of the main session: a mini window is never private (task 5.4).
    var siteZooms: SiteZoomStore? {
        session.siteZooms
    }

    /// Sign-in windows of the main session (task 5.8).
    var popupWindows: (any PopupWindowHosting)? {
        session.popupWindows
    }

    /// Blocker of the main session (task 6.2): its saved exceptions.
    var contentBlocking: ContentBlockerScope? {
        session.contentBlocking
    }

    /// Decisions of the mini window's profile (never private: they are saved).
    func sitePermissions(for page: BrowserTab) -> SitePermissionScope? {
        window(for: page).map { SitePermissionScope(store: session.sitePermissions, profileID: $0.profileID) }
    }

    /// History of the mini window's profile, without a Space (task 5.5).
    func historyScope(for page: BrowserTab) -> HistoryScope? {
        guard let store = session.history, let controller = window(for: page) else {
            return nil
        }
        return HistoryScope(store: store, profileID: controller.profileID, spaceID: nil)
    }
}
