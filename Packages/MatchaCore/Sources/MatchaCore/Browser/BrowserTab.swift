import Foundation
import Observation
import OSLog

/// A running tab: it owns its page (`BrowserPage`, made by the engine) and exposes its state to the interface.
/// The state is copied from the page as it reports it (`observeState`). The page can be released
/// (`unload`, or `suspend` for memory) and then recreated on demand (`makePageIfNeeded`).
@MainActor
@Observable
public final class BrowserTab: Identifiable {
    public let id: UUID
    /// Tab this one was opened from (link, `window.open`), if any.
    public let openerID: BrowserTab.ID?

    /// The tab's page; nil when it is unloaded.
    public private(set) var webPage: (any BrowserPage)?
    public private(set) var title: String?
    /// The page's address: that of a load as soon as it starts. For saving, history and sync only: what is shown or
    /// copied reads `displayedURL`, what acts on the displayed page reads `documentURL` (audit W4, review TR1).
    public private(set) var url: URL?
    /// Address to show (address pill, Peek, sign-in windows, security): the displayed document's (audit W4).
    public private(set) var displayedAddress = DisplayedAddress()
    /// True if everything the displayed page loaded came encrypted (`+Address`, audit W5).
    public private(set) var hasOnlySecureContent = false
    /// `url != nil`, tracked separately: a view that only needs to know whether the tab has an address
    /// (“Copy URL” menu) is not recomputed on every address change.
    public private(set) var hasURL = false
    public private(set) var isLoading = false
    public private(set) var progress = 0.0
    public private(set) var canGoBack = false
    public private(set) var canGoForward = false
    /// The site's icon, provided by `FaviconService`; nil as long as it is not known.
    public var favicon: Favicon?
    /// Original address and title of a pinned or favorite tab: it goes back to them when closed.
    public var pinnedURL: URL?
    public var pinnedTitle: String?
    /// Name the user gave a pinned tab or a favorite, shown in place of the page's title (`displayTitle`); never empty,
    /// nil for the page's title. It stays when the tab goes back to its original address, and goes with the tab
    /// becoming a today tab again (`TabManager+Names`).
    public var customTitle: String?
    /// Last time the tab was selected (restoring the selection, command bar ranking).
    public var lastActivity = Date.now
    /// Navigation state kept for restoration (back/forward history, scrolling).
    public var savedInteractionState: Data?
    /// The page's permission requests awaiting an answer (banner, task 5.2).
    public let permissionPrompts = PermissionPromptQueue()
    /// Find in page (bar, text, result; task 5.3).
    public let find = FindSession()
    /// Visits of the page recorded in the history (task 5.5).
    public let history = PageHistory()
    /// Putting to sleep to save memory (task 5.6).
    public let suspension = TabSuspension()
    /// Recovery after the page's process terminated (task 5.7).
    public let crash = PageCrashRecovery()
    /// Sound played by the page: speaker icon in the sidebar (task 5.10).
    public let audio = PageAudio()
    /// Downloads started by the page's document, and those waiting for the user (audit W7).
    public let pageDownloads = PageDownloads()
    /// Load that failed, shown in place of the page (`+LoadFailure`, audit K5).
    public let loadFailure = PageLoadFailure()
    /// JavaScript dialogs of the page's document (audit K1).
    public let pageDialogs = PageDialogState()
    /// A local page that refers to files it can't read (banner, review WB11).
    public let localFiles = PageLocalFiles()
    /// Translation of the page (task 9.2).
    public let translation = PageTranslation()
    /// Login forms of the page, for the vault's filling (`VAULT.md` § 8).
    public let vaultForms = VaultPageForms()
    /// The displayed document came over a certificate the user accepted for its website (“Not Secure”, audit K5); read
    /// from the document's own connection, whichever tab accepted it (`NavigationCoordinator+Authentication`, WB5).
    public var usesAcceptedCertificate = false
    /// A new web view of a tab that already has a title or an address (restored, unloaded) hasn't shown a document
    /// yet: its empty title and missing address don't replace the tab's (review WB19).
    @ObservationIgnored public private(set) var awaitsFirstDocument = false
    /// What the tab's local file may read, granted at its first load (`FileReadAccess`); nil for a website.
    public private(set) var fileReadAccess: URL?
    /// The displayed website may send notifications (`NavigationCoordinator+Notifications`): never put to sleep.
    public var canSendNotifications = false
    /// The page's zoom (`BrowserPage.zoom`, task 5.4), copied here for the menus: it only changes through
    /// `setPageZoom`. Pinch zoom (`magnification`) is separate.
    public private(set) var pageZoom = ZoomLevels.actualSize

    /// Receives what the page asks or reports (its host's navigation delegate), attached to each page created (and to
    /// the current one).
    @ObservationIgnored public weak var delegate: (any BrowserPageEvents & PageNotificationReceiving)? {
        didSet {
            webPage?.attach(delegate)
            webPage?.scriptRecipients.notifications = delegate
        }
    }

    /// What the tab's pages are made from (same profile, same settings on each recreation).
    @ObservationIgnored public private(set) var pageConfiguration: any BrowserPageConfiguration
    /// Address to load the next time the web view is created.
    @ObservationIgnored private var pendingURL: URL?
    /// State to restore the next time the web view is created, instead of reloading the address.
    @ObservationIgnored private var pendingInteractionState: Data?
    /// Following the current page's state, as long as it is kept.
    @ObservationIgnored private var observation: AnyObject?

    /// The first page is created with exactly this configuration (required for `window.open`), unless its scripts are
    /// already used by another page: copy with its own (blocker, task 6.2).
    public init(id: UUID = UUID(), configuration: any BrowserPageConfiguration, openerID: BrowserTab.ID? = nil) {
        self.id = id
        pageConfiguration = configuration.forNewTab()
        self.openerID = openerID
        find.performer = self
        history.page = self
        suspension.page = self
        crash.page = self
    }

    /// Tab restored from the saved data: it displays `url` and `title`, and only creates its page
    /// (which will load `url`) the first time it is shown. From saved data (`isSaved`: launch, sync), an address of
    /// another kind (`StoredTab.restorable`, review WB12) comes back as an empty tab, without its history; a tab closed
    /// in this session (kept in memory) comes back as it was.
    public convenience init(restoring stored: StoredTab, configuration: any BrowserPageConfiguration, isSaved: Bool = true) {
        self.init(id: stored.id, configuration: configuration)
        let served = Self.servedSchemes(of: configuration, among: [stored.url, stored.pinnedURL])
        let restorable = { (url: URL?) in isSaved ? StoredTab.restorable(url, servedSchemes: served) : url }
        let url = restorable(stored.url)
        setURL(url)
        displayedAddress.reset(to: url)
        title = stored.title
        pendingURL = url
        pinnedURL = restorable(stored.pinnedURL)
        pinnedTitle = stored.pinnedTitle
        customTitle = stored.customTitle
        lastActivity = stored.lastActivity
        let state = url == nil ? nil : stored.interactionState
        savedInteractionState = state
        pendingInteractionState = state
        fileReadAccess = stored.fileReadAccess
        // A source viewer the user had opened stays readable after a relaunch: only the app saves such an address, a
        // page can't navigate to one (review WB3).
        if let url {
            configuration.authorizeSourceViewer(url)
        }
    }

    /// The tab's page, created if needed: an unloaded tab then loads its address again (a new visit); a sleeping tab
    /// gets its page and its history back, without counting a new visit.
    @discardableResult
    public func makePageIfNeeded() -> any BrowserPage {
        if let webPage {
            return webPage
        }
        // A failure shown belongs to the previous page (review WB20).
        loadFailure.clear()
        let page = newPage()
        // Reusable copy for the next pages (reload, duplication).
        pageConfiguration = page.pageConfiguration
        webPage = page
        if suspension.isSuspended {
            // Before observing: the empty title and missing address of the new page do not replace the tab's.
            suspension.didResume(url: url)
            history.pageWillResume(url: url)
        }
        // Before the observation, whose first notification gives the new page's empty address.
        let shownURL = displayedURL
        awaitsFirstDocument = title != nil || url != nil
        observe(page)
        if let state = pendingInteractionState {
            // Restoration: page, history and scrolling, without reloading from the address. The tab's own page, shown
            // while it comes back.
            let savedURL = pendingURL ?? url
            pendingInteractionState = nil
            pendingURL = nil
            page.navigationState = state
            if let shownURL {
                displayedAddress.userDidRequest(shownURL)
            }
            // A state WebKit can't read restores no history (the list is restored at once, the page loads later): the
            // saved address loads instead (review WB19).
            if page.currentHistoryURL == nil, let savedURL {
                Logger.browser.notice("Unreadable navigation state: the tab loads its address")
                load(savedURL, in: page)
            }
        } else if let pendingURL {
            self.pendingURL = nil
            displayedAddress.userDidRequest(pendingURL)
            load(pendingURL, in: page)
        }
        return page
    }

    /// Releases the page (memory, sound, process), denies pending permission requests, forgets find in page and
    /// goes back to 100% (the site's zoom will come back with the page). The tab now displays `url` and `title`, and
    /// will load `url` when it is reopened.
    public func unload(resettingTo url: URL?, title: String?) {
        releasePage()
        // The failure was the released page's: ⌘R loads `url` again, not the address that failed (review WB20).
        loadFailure.clear()
        history.reset()
        suspension.reset()
        pendingURL = url
        // Back to the original address: the history is forgotten.
        pendingInteractionState = nil
        savedInteractionState = nil
        setURL(url)
        displayedAddress.reset(to: url)
        self.title = title
        canGoBack = false
        canGoForward = false
        pageZoom = ZoomLevels.actualSize
    }

    /// Puts the tab to sleep to save memory (task 5.6): its navigation state is kept and its web view released, like
    /// `unload`, but it keeps its address, title, icon, zoom and back/forward history.
    /// Once recreated, it reopens the same page (from its address if the state could not be read). `snapshot`: its
    /// snapshot.
    public func suspend(snapshot: TabSnapshot?, at date: Date = .now) {
        guard webPage != nil else {
            return
        }
        if !captureInteractionState() {
            // A state older than the displayed page (kept at the last load) must not replace it.
            savedInteractionState = nil
        }
        releasePage()
        history.reset()
        pendingURL = url
        pendingInteractionState = savedInteractionState
        suspension.didSuspend(snapshot: snapshot, at: date)
    }

    /// The tab goes away for good (closed, deleted, removed by sync): its page is released right away, as in
    /// `unload`, without waiting for the tab to be freed. A page still held elsewhere (window, SwiftUI, the engine)
    /// would otherwise keep running, sound included.
    public func discard() {
        releasePage()
    }

    /// Reads the page's title and address again (end of the reload of a tab woken from sleep). A page without an
    /// address (failed reload) does not empty the tab.
    public func syncWithPage() {
        guard let webPage, webPage.url != nil else {
            return
        }
        title = webPage.title
        setURL(webPage.url)
        displayedAddress.reset(to: webPage.url)
    }

    /// A new document is displayed, or the load ended: the address shown is the page's again (audit W4).
    public func documentDidChange() {
        awaitsFirstDocument = false
        displayedAddress.documentDidChange(to: webPage?.url)
        loadFailure.clear()
        updateCanGoBack()
    }

    /// A first load that failed leaves the page without an address: the tab keeps the one it couldn't open, to show
    /// it, save it and try again (audit K5).
    public func keepFailedAddress(_ url: URL) {
        if webPage?.url == nil {
            setURL(url)
        }
    }

    /// “Back” also leaves a failed load shown over the page it was leaving (audit K5).
    public func updateCanGoBack() {
        canGoBack = webPage?.canGoBack == true || (loadFailure.error != nil && webPage?.url != nil)
    }

    /// Loads `url`; `source`: the page whose link it is, if any; `isFromAnotherApp`: received from another app. A local
    /// file then reads less (`FileReadAccess`).
    public func load(_ url: URL, from source: URL? = nil, isFromAnotherApp: Bool = false) {
        // A note (task 12.5): shown by its card, never by a page.
        if NoteTab.noteID(in: url) != nil {
            showNote(at: url)
            return
        }
        let page = makePageIfNeeded()
        // A page other than the one put to sleep: no more snapshot on top; a crashed page leaves its message.
        suspension.endRestoring()
        crash.pageWillNavigate()
        displayedAddress.userDidRequest(url)
        loadFailure.clear()
        load(url, in: page, from: source, isFromAnotherApp: isFromAnotherApp)
    }

    /// A local file the user chose again (banner of `localFiles`, “Choose File…” of an unreadable file): it reads its
    /// folder, as with ⌘O, whatever the tab was granted before.
    public func openChosenFile(_ url: URL) {
        fileReadAccess = nil
        load(url)
    }

    /// The page's zoom (100% = 1); kept for the page recreated after an unload.
    public func setPageZoom(_ zoom: Double) {
        pageZoom = zoom
        webPage?.zoom = zoom
    }

    /// Releases the page: observation, sound (icon included), translation, loading, delegates; denies pending
    /// permission requests, ends the page's sheets, forgets find in page and the recovery from a process termination
    /// (message included).
    private func releasePage() {
        observation = nil
        endPageRequests()
        find.reset()
        endPageActivity()
        if let webPage {
            webPage.scriptRecipients.audio = nil
            // Suspended rather than paused: if the page outlives the tab, it cannot play again either.
            webPage.suspendAllMedia()
            webPage.stopLoading()
            webPage.attach(nil)
        }
        webPage = nil
        isLoading = false
        progress = 0
        crash.end()
    }

    private func load(_ url: URL, in page: any BrowserPage, from source: URL? = nil, isFromAnotherApp: Bool = false) {
        if url.isFileURL {
            // Moved, or chosen before a relaunch outside the Downloads folder: the engine would show nothing (review ON14).
            guard FileManager.default.isReadableFile(atPath: url.path) else {
                loadFailure.show(PageLoadError(unreadableFile: url), serverTrust: nil, certificateExceptions: nil)
                keepFailedAddress(url)
                return
            }
            // The access granted the first time, for “Try Again”, a reload after a crash or an unload, a relaunch.
            let access = fileReadAccess.flatMap { FileReadAccess.covers($0, url) ? $0 : nil }
                ?? FileReadAccess.readableURL(for: url, openedFrom: source, isFromAnotherApp: isFromAnotherApp)
            fileReadAccess = access
            page.loadFile(url, readAccess: access)
        } else {
            page.loadAddress(url)
        }
    }

    /// `hasURL` is only modified (and only notifies its observers) if the tab gains or loses its address. Another
    /// address makes the last find-in-page result obsolete.
    private func setURL(_ newURL: URL?) {
        if newURL != url {
            find.pageDidChange()
        }
        url = newURL
        hasURL = newURL != nil
    }
}

// MARK: Following the page

extension BrowserTab {
    /// Copies the page's state into the tab as it reports it; a page already replaced is ignored.
    private func observe(_ page: any BrowserPage) {
        let pageID = ObjectIdentifier(page)
        observation = page.observeState { [weak self] property in
            guard let self, let page = webPage, ObjectIdentifier(page) == pageID else {
                return
            }
            apply(property, of: page)
        }
    }

    private func apply(_ property: BrowserPageProperty, of page: any BrowserPage) {
        switch property {
        case .title:
            // Waking from sleep, process termination: the tab keeps its title until the reloaded page has one.
            if keepsTitleAndAddress, page.title?.isEmpty != false {
                return
            }
            title = page.title
            history.titleDidChange(to: page.title, pageURL: page.url)
        case .url:
            if keepsTitleAndAddress, page.url == nil {
                return
            }
            suspension.pageURLDidChange(to: page.url)
            setURL(page.url)
            displayedAddress.webViewURLDidChange(to: page.url, isLoading: page.isLoading)
            // Loading read from the page: the engine changes the address and the loading state together, before the
            // tab has copied the latter.
            history.urlDidChange(to: page.url, isLoading: page.isLoading)
        case .isLoading:
            isLoading = page.isLoading
        case .estimatedProgress:
            progress = page.estimatedProgress
        case .canGoBack:
            updateCanGoBack()
        case .canGoForward:
            canGoForward = page.canGoForward
        case .hasOnlySecureContent:
            hasOnlySecureContent = page.hasOnlySecureContent
        }
    }
}

// MARK: Notes in tabs

/// A tab that shows a note (task 12.5) instead of a page: kept in this file, which holds the tab's private state.
public extension BrowserTab {
    /// Makes the page of a tab about to be shown; a note tab has none (task 12.5).
    func loadIfNeeded() {
        if noteID == nil {
            makePageIfNeeded()
        }
    }

    /// Note shown by the tab (`NoteTab`); nil for a page.
    var noteID: UUID? {
        NoteTab.noteID(in: url)
    }

    /// The tab shows the note at `url` (`NoteTab`): no page, no history, no page state; its title is the note's
    /// (`setNoteTitle`).
    private func showNote(at url: URL) {
        releasePage()
        loadFailure.clear()
        history.reset()
        suspension.reset()
        pendingURL = nil
        pendingInteractionState = nil
        savedInteractionState = nil
        setURL(url)
        displayedAddress.reset(to: url)
        canGoBack = false
        canGoForward = false
        pageZoom = ZoomLevels.actualSize
    }

    /// Title of the note the tab shows (task 12.5).
    func setNoteTitle(_ title: String) {
        guard noteID != nil, self.title != title else {
            return
        }
        self.title = title
    }
}
