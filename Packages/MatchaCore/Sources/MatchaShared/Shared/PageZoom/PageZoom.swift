import Foundation
import MatchaCore

/// Zoom of a page with ⌘+, ⌘-, ⌘0 and the “Zoom” row of the site settings (task 5.4): `WKWebView.pageZoom`, like
/// the CSS `zoom` property on the whole page (text and layout follow, not just the image).
@MainActor
public enum PageZoom {
    /// True if `change` would modify the zoom of `page` (menus disabled at the end of the list or already at 100%).
    public static func canApply(_ change: ZoomLevels.Change, to page: BrowserTab) -> Bool {
        page.isLoaded && change.level(from: page.pageZoom) != nil
    }

    /// Applies `change` to `page`; with `siteZooms`, the zoom is remembered for its site and spreads to its other
    /// open pages. Returns the new zoom, or nil if nothing changes.
    @discardableResult
    public static func apply(_ change: ZoomLevels.Change, to page: BrowserTab, siteZooms: SiteZoomStore?) -> Double? {
        guard page.isLoaded, let level = change.level(from: page.pageZoom) else {
            return nil
        }
        set(level, on: page, siteZooms: siteZooms)
        return level
    }

    /// Gives `level` to `page`: to its site with `siteZooms` (its other open pages follow), otherwise to the page alone.
    /// The keyboard and the site settings' row go through here (review CO4).
    public static func set(_ level: Double, on page: BrowserTab, siteZooms: SiteZoomStore?) {
        if let siteZooms {
            siteZooms.setZoom(level, for: page)
        } else {
            page.setPageZoom(level)
        }
    }
}
