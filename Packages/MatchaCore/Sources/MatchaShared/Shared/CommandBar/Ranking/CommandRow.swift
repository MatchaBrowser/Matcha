import Foundation
import MatchaCore

/// Effect of a command bar row.
public nonisolated enum CommandTarget: Equatable, Sendable {
    /// Open the address in the target tab, or in a new tab.
    case open(URL)
    case switchToTab(TabReference)
    case perform(CommandActionID)
}

/// Row displayed by the command bar.
public nonisolated struct CommandRow: Identifiable, Equatable, Sendable {
    public enum Style: Equatable, Sendable {
        /// Open the typed text read as an address, or the unmodified ⌘L address.
        case openAddress
        /// Search the typed text.
        case search
        /// Search a domain name typed alone, as the 2nd row.
        case searchAlternative
        /// `spaceName` is nil for a tab of the displayed Space.
        case tab(TabReference, place: TabPlace, spaceName: String?)
        /// Tab of another Mac, opened here.
        case otherMacTab(deviceName: String)
        case history
        /// Note of the profile, opened in a tab (task 12.7).
        case note
        case suggestion
        case action(CommandActionID)
    }

    public let id: String
    public let style: Style
    /// Data displayed as is (address, page title, suggestion); action titles are already localized by their
    /// source.
    public let title: String
    /// Address displayed under the title, if there is one. Localized subtitles (“Search %@”) are produced by the
    /// view according to `style`.
    public let subtitle: String?
    /// Address opened or shown by the row; nil for actions.
    public let url: URL?
    public let target: CommandTarget

    public init(
        id: String,
        style: Style,
        title: String,
        subtitle: String? = nil,
        url: URL? = nil,
        target: CommandTarget,
    ) {
        self.id = id
        self.style = style
        self.title = title
        self.subtitle = subtitle
        self.url = url
        self.target = target
    }
}
