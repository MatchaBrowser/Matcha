import Foundation

/// Context menu of pages (task 5.9), delegate side: the window the engine opens for a Matcha item
/// (`BrowserWebView+PageMenu`) follows the choice recorded by the originating page, only once and within a second.
/// - “… in New Tab”: a background tab created with the configuration supplied by the engine, after the originating tab;
///   from Peek, after its originating tab, and Peek stays Peek; from a mini window, in the target Space (like ⌘-click);
///   from a sign-in window, as from its originating page (`TabHost.openWindow(configuration:from:inBackground:)`).
/// - “Open Link in Peek”: `TabHost.openInPeek` (hence `TabManager.openPeek(_:from:openingPoint:)`) with the requested
///   address, and the engine gets no window; if refused (tab no longer displayed, a link the app doesn't open itself:
///   `NavigationPolicy.opensElsewhere`), a background tab. The menu's window has no `window.opener` (checked): nothing
///   to keep.
/// - Link to another app (mailto:…): handed to that app, like ⌘-click.
extension NavigationCoordinator: PageMenuDelegate {
    public func pageMenuOffersPeek(in webPage: any BrowserPage) -> Bool {
        guard let tabHost, let page = tab(of: webPage) else {
            return false
        }
        return tabHost.navigationSource(of: page) == .tab
    }

    /// Save As… and Print…: on `webPage`; View Page Source: in a new foreground tab, after it (like a link opened in a
    /// new tab), same profile; Translate: with the translation sessions of its window (task 9.3).
    public func pageMenu(perform command: PageCommand, in webPage: any BrowserPage) {
        guard let tabHost, let page = tab(of: webPage) else {
            return
        }
        switch command {
        case .saveAs:
            dialogs.save(page)
        case .print:
            dialogs.print(page)
        case .viewSource:
            if let viewer = PageSource.viewerURL(for: page.documentURL) {
                webPage.pageConfiguration.authorizeSourceViewer(viewer)
                tabHost.openLink(viewer, configuration: webPage.pageConfiguration, from: page, inBackground: false)
            }
        case .goBack:
            page.goBack()
        case .goForward:
            page.goForward()
        case .translate:
            guard let host = webPage.translationHost else {
                return
            }
            if page.translation.isTranslated {
                host.showOriginal(page)
            } else {
                host.translate(page, into: nil)
            }
        }
    }

    public func pageMenuTranslation(in webPage: any BrowserPage) -> PageTranslation? {
        tab(of: webPage)?.translation
    }

    public func pageMenu(translateInto language: Locale.Language, in webPage: any BrowserPage) {
        guard let page = tab(of: webPage) else {
            return
        }
        webPage.translationHost?.translate(page, into: language)
    }

    /// True for a navigation to the source viewer that doesn't come from the app (`NavigationPolicy.allowsSourceViewer`,
    /// review WB3): it is cancelled.
    public func opensSourceViewerForAPage(_ action: PageNavigationAction, in page: any BrowserPage) -> Bool {
        guard let url = action.url, url.scheme?.lowercased() == PageSource.scheme else {
            return false
        }
        return !NavigationPolicy.allowsSourceViewer(
            url,
            type: action.kind,
            targetsMainFrame: action.targetFrame?.isMainFrame == true,
            requested: tab(of: page)?.displayedAddress.requested,
            displayed: displayedDocument(of: page),
        )
    }

    /// Context menu choice of `page` that this window must follow, if there is one; it is then forgotten.
    /// A window requested by the page itself (`target=_blank` link, form, given size, or after the deadline) never
    /// takes it.
    public func takePageMenuIntent(
        of page: any BrowserPage,
        for action: PageNavigationAction,
        features: PopupWindowFeatures,
    ) -> PageMenuIntent? {
        let request = PageMenuWindowRequest(navigationType: action.kind, opensPopupWindow: features.opensPopupWindow)
        return page.takePageMenuIntent(for: request, at: now())
    }

    /// Page of the window requested for `intent`; nil if the page opens elsewhere (Peek, another app). A link to another
    /// app: a mail or phone link opens at once, any other waits in the page's banner, which names the app (review WB4).
    public func openWindow(
        for intent: PageMenuIntent,
        configuration: any BrowserPageConfiguration,
        action: PageNavigationAction,
        from webPage: any BrowserPage,
        in tabHost: any TabHost,
    ) -> (any BrowserPage)? {
        let url = action.url
        if let url, !handles(url, in: webPage) {
            if NavigationPolicy.schemesOpenedFromMenu.contains(url.scheme?.lowercased() ?? "") {
                open(externally: url)
            } else {
                requestOpening(url, from: webPage, origin: requester(of: action, in: webPage))
            }
            return nil
        }
        guard let source = tab(of: webPage) else {
            return nil
        }
        let page = displayedDocument(of: webPage)
        let opensInPeek = intent.destination == .peek && url.map { NavigationPolicy.opensElsewhere($0, from: page) } == true
        if opensInPeek, let url, tabHost.openInPeek(url, from: source, openingPoint: intent.openingPoint) {
            return nil
        }
        return tabHost.openWindow(configuration: configuration, from: source, inBackground: true)
    }
}
