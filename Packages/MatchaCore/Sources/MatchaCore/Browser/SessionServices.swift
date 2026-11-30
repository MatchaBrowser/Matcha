import Foundation

/// What the app gives each browser session (audits C1 and C2): the services made once at launch (`AppEnvironment`)
/// and the parts of the interface that pages call (dialogs, sign-in windows). Handed down to the Spaces, their tabs
/// and their navigation delegate; the tests make their own, with no extension, download or window.
@MainActor
public struct SessionServices {
    /// The engine of the pages (`AppEnvironment`): their profiles and configurations (source viewer, extensions).
    public var engine: any BrowserEngine
    /// Icons of the websites (a private session makes its own, in memory).
    public var favicons: FaviconService
    /// The app's downloads; nil: pages can't download.
    public var downloads: DownloadManager?
    /// The app's blocker, while it is available (`ContentBlockerService.isAvailable`).
    public var contentBlocker: ContentBlockerService?
    /// JavaScript dialogs, files to send, logins, saving and printing of the pages.
    public var dialogs: any PageDialogPresenting
    /// Notifications of the pages; nil: they read “denied”.
    public var notifications: PageNotificationCenter?
    /// Other apps, which open the links the pages can't load (the platform's).
    public var externalApps: ExternalApps
    /// Today tabs of the account's other Macs, offered by the command bar; nil: none.
    public var otherMacs: OtherMacsTabs?
    /// Languages of the pages' translation (task 9.3).
    public var translationLanguages: TranslationLanguages
    /// Sign-in windows of a session; nil: a window opened with a size becomes a tab.
    public var makePopupWindows: @MainActor (PopupWindowSettings) -> (any PopupWindowHosting)?
    /// A page closes its Peek (`window.close()`): the interface also gives keyboard focus back to the page under it
    /// (`PeekActions`, review CO1); without interface, the Peek just closes.
    public var closePeek: @MainActor (TabManager) -> Void

    public init(
        engine: any BrowserEngine,
        favicons: FaviconService = FaviconService(directory: nil),
        downloads: DownloadManager? = nil,
        contentBlocker: ContentBlockerService? = nil,
        dialogs: any PageDialogPresenting = UnavailablePageDialogs(),
        notifications: PageNotificationCenter? = nil,
        externalApps: ExternalApps = .none,
        otherMacs: OtherMacsTabs? = nil,
        translationLanguages: TranslationLanguages = TranslationLanguages(),
        makePopupWindows: @escaping @MainActor (PopupWindowSettings) -> (any PopupWindowHosting)? = { _ in nil },
        closePeek: @escaping @MainActor (TabManager) -> Void = { $0.closePeek() },
    ) {
        self.engine = engine
        self.favicons = favicons
        self.downloads = downloads
        self.contentBlocker = contentBlocker
        self.dialogs = dialogs
        self.notifications = notifications
        self.externalApps = externalApps
        self.otherMacs = otherMacs
        self.translationLanguages = translationLanguages
        self.makePopupWindows = makePopupWindows
        self.closePeek = closePeek
    }

    /// Navigation delegate of pages, with these services.
    public func makeCoordinator() -> NavigationCoordinator {
        let coordinator = NavigationCoordinator()
        coordinator.dialogs = dialogs
        coordinator.downloadManager = downloads
        coordinator.notificationCenter = notifications
        coordinator.externalApps = externalApps
        return coordinator
    }
}
