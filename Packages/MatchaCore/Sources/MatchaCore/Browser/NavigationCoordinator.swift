import Foundation
import OSLog

/// Receives what the pages of a `TabHost` ask or report (`BrowserPageEvents`: the tabs of a Space and their Peek, the
/// mini windows or the sign-in windows): new windows, sign-in windows (`PopupWindowManager`), closing by the page,
/// links to other apps (`+ExternalApps`), clicks with modifiers, Peek, downloads, site permissions (`+Permissions`),
/// history (`+History`), termination of a page's process (`+Crash`), context menu of pages (`+PageMenu`), blocker
/// (task 6.2). The rules come from `NavigationPolicy`, `PopupWindowFeatures`, `DownloadPolicy`,
/// `SitePermissionPolicy`, `PageCrashPolicy` and `PendingPageMenuIntent`; the host decides where pages go. Every
/// engine's adapter speaks to it in the contract's terms (WebKit: `WebKitPageBridge`).
@MainActor
public final class NavigationCoordinator {
    public weak var tabHost: (any TabHost)?
    /// Receives the downloads (the app's, given by its host); nil: pages can't download.
    public var downloadManager: DownloadManager?
    /// Shows the notifications of the pages (`+Notifications`); nil: they read “denied”.
    public var notificationCenter: PageNotificationCenter?

    /// Other apps, which open the links the page can't load (`+ExternalApps`); replaced in tests.
    public var externalApps = ExternalApps.none
    /// JavaScript dialogs, files to send, logins, saving and printing (`+Dialogs`, `+Authentication`, `+PageMenu`): the
    /// app's, given by its host; replaced in tests.
    public var dialogs: any PageDialogPresenting = UnavailablePageDialogs()
    /// “Open links to other websites from Favorites and pinned tabs in Peek” setting, read at each click;
    /// replaceable in tests.
    public var opensPinnedLinksInPeek: () -> Bool = { BrowserSettings.pinnedLinksOpenInPeek() }
    /// Time of page process terminations (task 5.7); replaced in tests.
    public var now: () -> Date = { .now }

    public init() {}

    /// Tab, or page outside the sidebar, that shows `page`; nil for a page of no tab of the host.
    public func tab(of page: any BrowserPage) -> BrowserTab? {
        tabHost?.page(showing: page)
    }

    /// Permission decisions of the profile of `page`; nil for a page of no tab of the host.
    public func sitePermissions(for page: any BrowserPage) -> SitePermissionScope? {
        tab(of: page).flatMap { tabHost?.sitePermissions(for: $0) }
    }

    private func request(for action: PageNavigationAction, in page: any BrowserPage) -> NavigationRequest {
        let url = action.url
        // Without a host, the page is placed nowhere: a Shift-click stays a click there.
        let tab = tab(of: page)
        let source = tab.flatMap { tabHost?.navigationSource(of: $0) } ?? .other
        let isFavoriteOrPinned = tab.map { tabHost?.isFavoriteOrPinned($0) == true } == true
        return NavigationRequest(
            url: url,
            navigationType: action.kind,
            modifiers: action.modifiers,
            buttonNumber: action.mouseButtons,
            targetsMainFrame: action.targetFrame?.isMainFrame ?? true,
            isFromMainFrame: action.sourceFrame?.isMainFrame ?? true,
            isSchemeHandledByWebView: url.map { handles($0, in: page) } ?? true,
            opensNewWindow: action.targetFrame == nil,
            pageURL: displayedDocument(of: page),
            shouldPerformDownload: action.shouldPerformDownload,
            source: source,
            opensOtherSitesInPeek: source == .tab && isFavoriteOrPinned && opensPinnedLinksInPeek(),
        )
    }

    /// Address of the document `page` displays, never the one being loaded (audit W4, review WB1).
    public func displayedDocument(of page: any BrowserPage) -> URL? {
        tab(of: page)?.documentURL ?? page.currentHistoryURL
    }

    /// Website that asks for `action` (review WB1): the origin of the document of its frame, never the address being
    /// loaded; without a frame (a load started by the app), the displayed document's.
    public func requester(of action: PageNavigationAction, in page: any BrowserPage) -> SiteOrigin? {
        guard let frame = action.sourceFrame else {
            return displayedDocument(of: page).flatMap(SiteOrigin.init(url:))
        }
        return frame.origin.siteOrigin
    }

    /// True if the page loads this scheme itself (the engine, its extension pages, or a handler of the app): never
    /// handed to another app.
    public func handles(_ url: URL, in page: any BrowserPage) -> Bool {
        guard let scheme = url.scheme?.lowercased() else {
            return true
        }
        return page.handlesScheme(scheme)
    }

    public func open(externally url: URL) {
        let scheme = url.scheme ?? "?"
        if externalApps.open(url) {
            Logger.browser.info("\(scheme, privacy: .public): link handed to another app")
        } else {
            Logger.browser.notice("No app handles \(scheme, privacy: .public): links")
        }
    }

    /// Link to open in Peek; false if the host cannot open it (the link then proceeds as usual).
    private func openInPeek(_ url: URL, from page: any BrowserPage) -> Bool {
        guard let tabHost, let tab = tab(of: page) else {
            return false
        }
        return tabHost.openInPeek(url, from: tab, openingPoint: page.peekOpeningPoint)
    }

    /// Navigation allowed. Blocker (task 6.2): for the main document, the page's lists are set first, or removed if
    /// the destination site is an exception; they thus apply from this very load (checked).
    private func allow(
        _ action: PageNavigationAction,
        in page: any BrowserPage,
        decide: @MainActor @Sendable (PageNavigationDecision) -> Void,
    ) {
        if action.targetFrame?.isMainFrame == true {
            tabHost?.contentBlocking?.prepare(page, for: action.url)
            prepareNotifications(for: page, destination: action.url)
        }
        decide(.allow)
    }

    /// Blocker (task 6.2): an allowed navigation that does not complete (network error, response turned into a
    /// download) leaves the displayed page, whose lists return to the state of its document. Except on cancellation:
    /// most often another navigation, already prepared, is replacing it.
    public func provisionalNavigationDidFail(in page: any BrowserPage, error: any Error) {
        let error = error as NSError
        guard error.domain != NSURLErrorDomain || error.code != NSURLErrorCancelled else {
            return
        }
        tabHost?.contentBlocking?.prepare(page, for: page.currentHistoryURL)
    }
}

extension NavigationCoordinator: BrowserPageEvents {
    /// New page displayed (tab, Peek or mini window): known icon of its domain, or a placeholder badge until something
    /// better comes, and zoom of its site (task 5.4). The permission requests of the old page no longer apply: refused;
    /// its sound stopped with it (task 5.10); the new document is in its own language (task 9.2).
    public func pageDidCommit(_ page: any BrowserPage) {
        guard let tabHost, let tab = tab(of: page) else {
            return
        }
        // Blocker (task 6.2): realigned on the displayed document (redirect, back from the cache).
        tabHost.contentBlocking?.prepare(page, for: page.url)
        tab.documentDidChange()
        updateCertificateException(of: tab, in: page)
        tab.permissionPrompts.denyAll()
        tab.pageDownloads.documentDidChange()
        tab.pageDialogs.documentDidChange()
        tab.localFiles.documentDidChange()
        tab.audio.reset()
        tab.translation.documentDidChange()
        tab.vaultForms.pageChanged()
        notificationsDocumentDidChange(in: page, page: tab)
        tabHost.faviconService.showCachedIcon(on: tab, host: page.url?.host())
        tabHost.siteZooms?.pageDidCommit(tab, url: page.url)
    }

    public func pageDidFinish(_ page: any BrowserPage) {
        guard let tabHost, let tab = tab(of: page) else {
            return
        }
        // Page woken from sleep reloaded (task 5.6): its snapshot gives way to the page; page reloaded after its
        // process stopped (5.7): the tab follows its page again.
        tab.suspension.endRestoring()
        tab.crash.end()
        tab.documentDidChange()
        updateCertificateException(of: tab, in: page)
        tabHost.faviconService.refreshIcon(of: tab)
        tab.localFiles.pageDidFinishLoading(in: page, url: page.url, access: tab.fileReadAccess)
        // Its language, to offer its translation (task 9.3).
        tab.translation.pageDidFinishLoading(in: page, url: page.url)
        // Recorded at each loaded page: a crash does not lose the history.
        tab.captureInteractionState()
        // Visit recorded in the profile's history (task 5.5), never for a private window.
        tab.history.pageDidFinishLoading(url: page.url, title: page.title, scope: tabHost.historyScope(for: tab))
    }

    public func page(
        _ page: any BrowserPage,
        decidePolicyFor action: PageNavigationAction,
        decide: @escaping @MainActor @Sendable (PageNavigationDecision) -> Void,
    ) {
        recordClick(action, in: page)
        if opensSourceViewerForAPage(action, in: page) {
            Logger.browser.notice("Source viewer asked for by a page: cancelled")
            decide(.cancel)
            return
        }
        switch NavigationPolicy.decide(request(for: action, in: page)) {
        case .allow:
            allow(action, in: page, decide: decide)
        case .cancel:
            decide(.cancel)
        case let .openExternally(url):
            decide(.cancel)
            requestOpening(url, from: page, origin: requester(of: action, in: page))
        case let .openInNewTab(url, inBackground):
            decide(.cancel)
            // Same configuration as the originating page: same profile.
            if let tabHost, let tab = tab(of: page) {
                tabHost.openLink(url, configuration: page.pageConfiguration, from: tab, inBackground: inBackground)
            }
        case let .openInPeek(url):
            if openInPeek(url, from: page) {
                decide(.cancel)
            } else {
                allow(action, in: page, decide: decide)
            }
        case .download:
            // A frame inside the page asks, or is the target: a subframe's download (audit W7, review WB1).
            let isSubframe = action.targetFrame?.isMainFrame == false || action.sourceFrame?.isMainFrame == false
            let origin = requester(of: action, in: page)
            startDownload(in: page, isSubframe: isSubframe, origin: origin) { decide($0 ? .download : .cancel) }
        }
    }

    /// A response the engine cannot display, or an attachment, becomes a download (if the page may download it:
    /// `+Downloads`). The website asking is that of the displayed document, never the file's address (often a CDN,
    /// review WB1).
    public func page(
        _ page: any BrowserPage,
        decidePolicyFor response: PageNavigationResponse,
        decide: @escaping @MainActor @Sendable (PageNavigationDecision) -> Void,
    ) {
        let download = DownloadResponse(response.response, canShowMIMEType: response.canShowMIMEType)
        guard DownloadPolicy.shouldDownload(download) else {
            decide(.allow)
            return
        }
        let origin = displayedDocument(of: page).flatMap(SiteOrigin.init(url:))
        startDownload(in: page, isSubframe: !response.isForMainFrame, origin: origin) { decide($0 ? .download : .cancel) }
    }

    /// Hands to `downloadManager` a download the engine has just created. The originating page is the request's
    /// referrer, otherwise the displayed page (never the address being loaded, which is the file's).
    public func page(_ page: any BrowserPage, didStart download: any PageDownload) {
        guard let downloadManager else {
            download.cancelDownload()
            return
        }
        let referrer = download.originalRequest?.value(forHTTPHeaderField: "Referer").flatMap(URL.init(string:))
        downloadManager.track(download, scope: tabHost?.downloadScope ?? .regular, pageURL: referrer ?? page.currentHistoryURL)
        if let tab = tab(of: page) {
            tabHost?.downloadDidStart(in: tab)
        }
    }

    /// `target=_blank` link or `window.open`: the new page must be created with the supplied configuration, otherwise
    /// `window.opener` does not work. The engine then loads the request in it. A window whose page gives its size
    /// (Google, Apple or bank sign-in) opens in its own small window (task 5.8), even from Peek (which stays Peek) or a
    /// mini window; otherwise, the host turns it into a tab (or a mini window). A window opened for a context menu
    /// choice (task 5.9) follows that choice (`+PageMenu`).
    public func page(
        _ page: any BrowserPage,
        requestsWindowWith configuration: any BrowserPageConfiguration,
        for action: PageNavigationAction,
        features: PopupWindowFeatures,
    ) -> (any BrowserPage)? {
        guard let tabHost, let tab = tab(of: page) else {
            return nil
        }
        if let intent = takePageMenuIntent(of: page, for: action, features: features) {
            return openWindow(for: intent, configuration: configuration, action: action, from: page, in: tabHost)
        }
        guard features.opensPopupWindow, let popupWindows = tabHost.popupWindows else {
            return tabHost.openWindow(configuration: configuration, from: tab, inBackground: false)
        }
        // Never the address: only the host.
        let host = action.url?.host() ?? "?"
        Logger.browser.info("Sign-in window opened (\(host, privacy: .private))")
        return popupWindows.open(configuration: configuration, features: features, opener: PopupOpener(host: tabHost, page: tab))
    }

    /// The page called `window.close()`.
    public func pageDidRequestClose(_ page: any BrowserPage) {
        if let tab = tab(of: page) {
            tabHost?.closePage(tab)
        }
    }
}
