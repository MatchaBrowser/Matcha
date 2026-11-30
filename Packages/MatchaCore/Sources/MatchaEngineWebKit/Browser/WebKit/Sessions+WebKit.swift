import MatchaCore
import MatchaMac
import SwiftData
import WebKit

/// The sessions' engine and profiles as WebKit's objects, for the interface and the parts of the core still to move
/// behind the engine contract. Every engine and profile of this app is WebKit's.
public extension SessionServices {
    /// Services of a WebKit session on this Mac, the engine made here (tests, sessions without the app's environment).
    init(
        favicons: FaviconService = FaviconService(directory: nil),
        downloads: DownloadManager? = nil,
        contentBlocker: ContentBlockerService? = nil,
        dialogs: any PageDialogPresenting = UnavailablePageDialogs(),
        notifications: PageNotificationCenter? = nil,
        otherMacs: OtherMacsTabs? = nil,
        translationLanguages: TranslationLanguages = TranslationLanguages(),
        makePopupWindows: @escaping @MainActor (PopupWindowSettings) -> (any PopupWindowHosting)? = { _ in nil },
        closePeek: @escaping @MainActor (TabManager) -> Void = { $0.closePeek() },
    ) {
        self.init(
            engine: WebConfigurationFactory(),
            favicons: favicons,
            downloads: downloads,
            contentBlocker: contentBlocker,
            dialogs: dialogs,
            notifications: notifications,
            externalApps: .system,
            otherMacs: otherMacs,
            translationLanguages: translationLanguages,
            makePopupWindows: makePopupWindows,
            closePeek: closePeek,
        )
    }

    /// WebKit's configuration factory: the engine.
    var pages: WebConfigurationFactory {
        guard let pages = engine as? WebConfigurationFactory else {
            preconditionFailure("An engine other than WebKit")
        }
        return pages
    }
}

public extension TabManager {
    /// Tabs of the website data store `websiteDataStore` (a Space's profile, or a window's own tabs).
    convenience init(
        websiteDataStore: WKWebsiteDataStore,
        services: SessionServices = SessionServices(),
        downloadScope: DownloadScope = .regular,
    ) {
        self.init(profile: websiteDataStore, services: services, downloadScope: downloadScope)
    }

    /// Data store (cookies, storage) of these tabs.
    var websiteDataStore: WKWebsiteDataStore {
        guard let store = profile as? WKWebsiteDataStore else {
            preconditionFailure("A profile of another engine")
        }
        return store
    }

    /// Configuration of new pages (source viewer, web extensions).
    var pages: WebConfigurationFactory {
        guard let pages = engine as? WebConfigurationFactory else {
            preconditionFailure("An engine other than WebKit")
        }
        return pages
    }
}

public extension BrowserSession {
    /// A session whose pages are WebKit's, its services made here (tests).
    convenience init(container: ModelContainer, isPrivate: Bool = false) throws {
        try self.init(container: container, isPrivate: isPrivate, services: SessionServices())
    }

    /// Session of a private window, with WebKit's services made here (tests).
    static func makePrivate() -> BrowserSession {
        makePrivate(services: SessionServices())
    }

    /// The profile's data store (`engineProfile(for:)`).
    func dataStore(for profile: ProfileRecord?) -> WKWebsiteDataStore {
        guard let store = engineProfile(for: profile) as? WKWebsiteDataStore else {
            preconditionFailure("A profile of another engine")
        }
        return store
    }

    /// Stores of all profiles.
    func allDataStores() -> [WKWebsiteDataStore] {
        profiles.map(dataStore(for:))
    }
}
