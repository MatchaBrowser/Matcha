import Foundation

/// Arc's sidebar read from `StorableSidebar.json` (task 7.1): its Spaces, with their pinned and open tabs, and the
/// favorites of each profile. Pure type.
public nonisolated struct ArcSidebar: Equatable, Sendable {
    /// Arc profile: the default one, or an added profile (name of its folder, like “Profile 1”).
    public enum Profile: Hashable, Sendable {
        case `default`
        case custom(String)
    }

    /// Icon of an Arc Space: a name from its icon set (`skull`, `grid`…), or an emoji.
    public enum Icon: Equatable, Sendable {
        case named(String)
        case emoji(String)
    }

    public struct Space: Equatable, Sendable {
        public var name: String
        public var icon: Icon?
        /// Colors of the Arc theme (from 0 to 3, in order), without transparency.
        public var colors: [ThemeColor]
        public var profile: Profile
        /// Pinned tabs, folders included.
        public var pinned: [ImportNode]
        /// Open tabs (not pinned).
        public var openTabs: [ImportNode]

        public init(
            name: String,
            icon: Icon? = nil,
            colors: [ThemeColor],
            profile: Profile,
            pinned: [ImportNode],
            openTabs: [ImportNode],
        ) {
            self.name = name
            self.icon = icon
            self.colors = colors
            self.profile = profile
            self.pinned = pinned
            self.openTabs = openTabs
        }
    }

    public var spaces: [Space]
    /// Favorites (Arc's “Top Apps”) of each profile, in order.
    public var favorites: [Profile: [ImportedTab]]
    /// Arc notes and items without a recognized address, left out.
    public var skippedItems: Int
    /// Items beyond `ArcSidebarParser.maximumItems`, left out.
    public var itemsBeyondLimit = 0

    public init(
        spaces: [Space],
        favorites: [Profile: [ImportedTab]],
        skippedItems: Int,
        itemsBeyondLimit: Int = 0,
    ) {
        self.spaces = spaces
        self.favorites = favorites
        self.skippedItems = skippedItems
        self.itemsBeyondLimit = itemsBeyondLimit
    }

    public var favoriteCount: Int {
        favorites.values.reduce(0) { $0 + $1.count }
    }

    /// Profiles added in Arc (other than the default one), in the order of their first appearance.
    public var customProfiles: [String] {
        var names: [String] = []
        for profile in spaces.map(\.profile) {
            if case let .custom(name) = profile, !names.contains(name) {
                names.append(name)
            }
        }
        let favoriteOnly = favorites.keys.compactMap { profile -> String? in
            if case let .custom(name) = profile, !names.contains(name) {
                return name
            }
            return nil
        }
        return names + favoriteOnly.sorted()
    }
}
