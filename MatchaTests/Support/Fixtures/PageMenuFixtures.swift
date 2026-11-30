import Foundation

/// WebKit's context menus, as the identifiers of their items (nil for a separator): shared by the menu plan's tests and
/// the WebKit menu's.
public nonisolated enum PageMenuFixtures {
    /// Link menu, in WebKit's order.
    public static let linkMenu: [String?] = [
        "WKMenuItemIdentifierOpenLink",
        "WKMenuItemIdentifierOpenLinkInNewWindow",
        "WKMenuItemIdentifierDownloadLinkedFile",
        "WKMenuItemIdentifierCopyLink",
        nil,
        "WKMenuItemIdentifierShareMenu",
    ]

    /// Image menu.
    public static let imageMenu: [String?] = [
        "WKMenuItemIdentifierOpenImageInNewWindow",
        "WKMenuItemIdentifierDownloadImage",
        "WKMenuItemIdentifierCopyImage",
        "WKMenuItemIdentifierCopySubject",
        "WKMenuItemIdentifierRevealImage",
        nil,
    ]
}
