import Foundation
import MatchaCore

/// What a row needs for its icon.
@MainActor
public struct CommandRowIcons {
    public let faviconService: FaviconService
    /// Live tab of a tab row; nil if it no longer exists (or if the bar does not offer tabs).
    public let tab: (TabReference) -> BrowserTab?

    public init(
        faviconService: FaviconService,
        tab: @escaping (TabReference) -> BrowserTab?,
    ) {
        self.faviconService = faviconService
        self.tab = tab
    }
}
