import Foundation

/// Sign-in windows of a session (task 5.8), as the pages and the session see them: windows are interface
/// (`PopupWindowManager`), made by the app for each session (`SessionServices.makePopupWindows`, audit C1).
@MainActor
public protocol PopupWindowHosting: AnyObject {
    /// Blocker of the session (task 6.2), given by the session.
    var contentBlocking: ContentBlockerScope? { get set }
    /// Opens a sign-in window and returns its page, created with `configuration` as is (otherwise `window.opener`
    /// does not work).
    func open(configuration: any BrowserPageConfiguration, features: PopupWindowFeatures, opener: PopupOpener) -> any BrowserPage
    /// True if a window opened by `page` is still open: `page` must not be suspended (task 5.6).
    func hasOpenWindow(openedBy page: BrowserTab) -> Bool
    /// Closes the windows whose pages use `profile`'s data (profile deleted).
    func closeWindows(using profile: any BrowserProfile)
    /// Closes every window (private window closed).
    func closeAll()
}

/// What a session gives its sign-in windows.
@MainActor
public struct PopupWindowSettings {
    public let services: SessionServices
    /// Window their downloads go back to: the session's.
    public let downloadScope: DownloadScope
    /// Per-site page zoom of the session (task 5.4).
    public let siteZooms: SiteZoomStore?
    /// Private window: dark sign-in windows, like it.
    public let isPrivate: Bool

    public init(
        services: SessionServices,
        downloadScope: DownloadScope,
        siteZooms: SiteZoomStore? = nil,
        isPrivate: Bool,
    ) {
        self.services = services
        self.downloadScope = downloadScope
        self.siteZooms = siteZooms
        self.isPrivate = isPrivate
    }
}
