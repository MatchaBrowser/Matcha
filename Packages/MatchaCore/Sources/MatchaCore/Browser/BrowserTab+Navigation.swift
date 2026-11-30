import Foundation

/// Load state, displayed title and navigation commands of the page (buttons, menus, shortcuts).
public extension BrowserTab {
    /// The page goes: its permission requests are denied, its sheets end (review IU15).
    func endPageRequests() {
        permissionPrompts.denyAll()
        pageDialogs.endSheets()
    }

    var isLoaded: Bool {
        webPage != nil
    }

    /// Displayed as loaded in the sidebar (full title, close button): page present, or put to sleep to save memory,
    /// which must not change anything in the display (task 5.6).
    var appearsLoaded: Bool {
        webPage != nil || suspension.isSuspended
    }

    /// The schemes of `urls` that the app serves to the pages of `configuration` (the source viewer).
    static func servedSchemes(of configuration: any BrowserPageConfiguration, among urls: [URL?]) -> Set<String> {
        Set(urls.compactMap { $0?.scheme?.lowercased() }.filter { configuration.servesScheme($0) })
    }

    /// Title to display in the sidebar, the command bar and the menus: the name the user gave the tab, otherwise
    /// `pageTitle`.
    var displayTitle: String {
        if let customTitle, !customTitle.isEmpty {
            return customTitle
        }
        return pageTitle
    }

    /// The page's title (window title, printing), otherwise the host of the address shown, otherwise “New Tab”; never
    /// the host of a load that isn't displayed yet (review TR1).
    var pageTitle: String {
        if let title, !title.isEmpty {
            return title
        }
        if let host = displayedURL?.host(), !host.isEmpty {
            return host
        }
        return displayedURL?.absoluteString ?? String(localized: "New Tab", bundle: .module)
    }

    /// Navigation commands lead away from the page woken from sleep: no more snapshot on top of it; a crashed page
    /// (task 5.7) leaves its message; a failed load (audit K5) goes away, and “Back” returns to the page under it.
    func goBack() {
        if leaveLoadFailure() {
            return
        }
        suspension.endRestoring()
        crash.pageWillNavigate()
        webPage?.navigateBack()
    }

    func goForward() {
        loadFailure.clear()
        suspension.endRestoring()
        crash.pageWillNavigate()
        webPage?.navigateForward()
    }

    /// After the process terminated (task 5.7: automatic reload, the message's button, ⌘R), reloading is not a new
    /// history visit, like waking from sleep; a page terminated before it displayed anything (nothing to reload) loads
    /// its address.
    func reload() {
        if retryFailedLoad() {
            return
        }
        suspension.endRestoring()
        guard crash.isRecovering else {
            webPage?.reloadPage()
            return
        }
        crash.pageWillNavigate()
        history.pageWillResume(url: url)
        if webPage?.reloadPage() != true, let url {
            load(url)
        }
    }

    /// ⌥⌘R: reloads without the cache. A failed load or a crashed page reloads as with ⌘R.
    func reloadFromOrigin() {
        guard let webPage, !crash.isRecovering else {
            reload()
            return
        }
        if retryFailedLoad() {
            return
        }
        suspension.endRestoring()
        webPage.reloadPageFromOrigin()
    }

    func stop() {
        webPage?.stopLoading()
    }
}
