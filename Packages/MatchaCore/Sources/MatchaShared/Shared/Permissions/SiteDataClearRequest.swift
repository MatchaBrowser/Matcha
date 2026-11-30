import Foundation
import MatchaCore

/// Clearing a site's cookies and data, requested from the site settings panel (task 5.2): the tab and its site at
/// the time of the click.
public struct SiteDataClearRequest {
    public let tab: BrowserTab
    public let origin: SiteOrigin

    public init(
        tab: BrowserTab,
        origin: SiteOrigin,
    ) {
        self.tab = tab
        self.origin = origin
    }

    /// Clears the site's data in the profile of the tab (private window: its own) and its icon (review SV1), then
    /// reloads the page.
    public func perform(favicons: FaviconService) async {
        let profile = tab.webPage?.pageConfiguration.profile ?? tab.pageConfiguration.profile
        await profile.removeData(forHost: origin.host)
        await favicons.removeIcon(forHost: origin.host)
        tab.reload()
    }
}
