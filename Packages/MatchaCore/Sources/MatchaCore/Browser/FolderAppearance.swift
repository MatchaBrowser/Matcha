import Foundation

/// Appearance of a folder of pinned tabs, chosen in its customization panel: icon, text color and background color
/// (nil: the system ones). The colors are displayed as is, in light as in dark mode.
public nonisolated struct FolderAppearance: Hashable, Sendable {
    public var icon = SidebarIcon.default
    public var textColor: ThemeColor?
    public var backgroundColor: ThemeColor?

    public init(
        icon: SidebarIcon = SidebarIcon.default,
        textColor: ThemeColor? = nil,
        backgroundColor: ThemeColor? = nil,
    ) {
        self.icon = icon
        self.textColor = textColor
        self.backgroundColor = backgroundColor
    }

    public static let `default` = FolderAppearance()

    public var isDefault: Bool {
        self == .default
    }

    /// Color of the name and symbol: the chosen one; otherwise, on a chosen background, black or white, whichever is
    /// more readable on that background; otherwise nil (system text color).
    public var displayedTextColor: ThemeColor? {
        textColor ?? backgroundColor?.readableTextColor
    }

    /// The same appearance as it will be stored and read back: colors reduced to 8 bits per component (`#RRGGBB`),
    /// emoji and symbol name checked (invalid: the default icon). An arrangement held in memory this way is identical
    /// after a round trip through the database.
    public var normalized: FolderAppearance {
        FolderAppearance(storedIcon: storedIcon, textColorHex: storedTextColor, backgroundColorHex: storedBackgroundColor)
    }
}
