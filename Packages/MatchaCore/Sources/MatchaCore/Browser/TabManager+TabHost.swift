import CoreGraphics
import Foundation

/// The pages of a Space as seen by the navigation delegate: placed tabs and Peek (task 4.4).
extension TabManager: TabHost {
    public func page(showing webPage: any BrowserPage) -> BrowserTab? {
        tabOrPeek(showing: webPage)
    }

    public func navigationSource(of page: BrowserTab) -> NavigationSource {
        if isPeek(page) {
            return .peek
        }
        return tab(withID: page.id) === page ? .tab : .other
    }

    public func isFavoriteOrPinned(_ page: BrowserTab) -> Bool {
        guard tab(withID: page.id) === page, let place = place(of: page) else {
            return false
        }
        return place != .today
    }

    /// After the source tab; from the Peek, after its source tab. Selected in the window that shows it.
    public func openLink(_ url: URL, configuration: any BrowserPageConfiguration, from page: BrowserTab, inBackground: Bool) {
        acting(for: page) {
            // The document on screen, never one being loaded (review WB11): a local file reads less.
            insertTab(configuration: configuration, after: insertionAnchor(for: page), select: !inBackground).load(
                url,
                from: page.documentURL ?? page.webPage?.currentHistoryURL,
            )
        }
    }

    /// Window without a size opened by the Peek: the Peek first becomes a tab, so that `window.opener` stays valid.
    /// A sign-in window (size given, task 5.8) goes into its own window and the Peek stays a Peek
    /// (`NavigationCoordinator`). In the background (context menu, task 5.9): after the source tab, or the Peek's,
    /// which stays a Peek.
    public func openWindow(configuration: any BrowserPageConfiguration, from page: BrowserTab, inBackground: Bool) -> (any BrowserPage)? {
        if inBackground {
            // In the window that shows the page: never selected in another window showing this Space (review ON13).
            return acting(for: page) {
                insertTab(configuration: configuration, after: insertionAnchor(for: page), select: false).makePageIfNeeded()
            }
        }
        return acting(for: page) {
            let opener = tab(withID: page.id) === page ? page : (isPeek(page) ? openPeekAsTab() : nil)
            return insertTab(configuration: configuration, after: opener, select: true).makePageIfNeeded()
        }
    }

    /// Refused if the source page is not displayed.
    public func openInPeek(_ url: URL, from page: BrowserTab, openingPoint: CGPoint) -> Bool {
        guard tab(withID: page.id) === page || isPeek(page), canPeek(from: page) else {
            return false
        }
        openPeek(url, from: page, openingPoint: openingPoint)
        return true
    }

    /// Tabs and Peek share the Space's profile.
    public func sitePermissions(for _: BrowserTab) -> SitePermissionScope? {
        sitePermissions
    }

    /// Tabs and Peek: the profile and the Space of this Space.
    public func historyScope(for _: BrowserTab) -> HistoryScope? {
        history
    }

    /// The Peek is visible: it only opens on top of a displayed page and closes with it. A tab is visible if it is
    /// displayed in an open window (selected or pane of its split, in the displayed Space: notion from task 5.6);
    /// without this tracking (tests), if it is displayed by this Space.
    public func isVisible(_ page: BrowserTab) -> Bool {
        if peek?.tab === page {
            return true
        }
        guard tab(withID: page.id) === page else {
            return false
        }
        return lifecycle?.isVisible(page) ?? displayedTabIDs.contains(page.id)
    }

    public func closePage(_ page: BrowserTab) {
        if isPeek(page) {
            closePeekFromPage(self)
        } else if tab(withID: page.id) === page {
            close(page)
        }
    }

    /// A page acts (link, window): `body` applies to the window that shows it, or its Peek's source tab; the active
    /// window stays the same.
    private func acting<Result>(for page: BrowserTab, _ body: () -> Result) -> Result {
        let id = tab(withID: page.id) === page ? page.id : (isPeek(page) ? peek?.sourceTabID : nil)
        let previous = activeViewer
        if let id, let viewer = viewer(showing: id) {
            activate(viewer)
        }
        defer { activate(previous) }
        return body()
    }
}
