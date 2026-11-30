import Foundation

// Fields of the sidebar's records (`SYNC.md` § 2.1), read leniently (§ 2.9): an unreadable field takes its default
// value, except the parent, without which the record is ignored.

/// Fields of a profile.
public nonisolated struct SyncProfileFields: Codable, Equatable, Sendable {
    public var name: String
    public var order: Double

    public init(name: String, order: Double) {
        self.name = name
        self.order = order
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = container.lenient(String.self, forKey: .name) ?? ""
        order = container.order(forKey: .order)
    }
}

/// Fields of a Space: `symbol` as in `SpaceRecord.symbol`, `theme` as in `SpaceTheme` (nil: default theme).
public nonisolated struct SyncSpaceFields: Codable, Equatable, Sendable {
    public var name: String
    public var symbol: String
    public var theme: SpaceTheme?
    public var order: Double
    public var profileId: UUID

    public init(name: String, symbol: String, theme: SpaceTheme?, order: Double, profileId: UUID) {
        self.name = name
        self.symbol = symbol
        self.theme = theme
        self.order = order
        self.profileId = profileId
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        profileId = try container.required(UUID.self, forKey: .profileId)
        name = container.lenient(String.self, forKey: .name) ?? ""
        symbol = container.lenient(String.self, forKey: .symbol) ?? SidebarIcon.defaultSpaceSymbol
        theme = container.lenient(SpaceTheme.self, forKey: .theme).map { SpaceTheme(name: $0.name, colors: $0.colors, angle: $0.angle) }
        order = container.order(forKey: .order)
    }
}

/// Fields of a folder of pinned tabs: `icon` as in `FolderRecord.iconValue`, colors as “#RRGGBB”.
public nonisolated struct SyncFolderFields: Codable, Equatable, Sendable {
    public var name: String
    public var order: Double
    public var isCollapsed: Bool
    public var spaceId: UUID
    public var parentId: UUID?
    public var icon: String?
    public var textColor: String?
    public var backgroundColor: String?

    public init(
        name: String,
        order: Double,
        isCollapsed: Bool,
        spaceId: UUID,
        parentId: UUID? = nil,
        icon: String? = nil,
        textColor: String? = nil,
        backgroundColor: String? = nil,
    ) {
        self.name = name
        self.order = order
        self.isCollapsed = isCollapsed
        self.spaceId = spaceId
        self.parentId = parentId
        self.icon = icon
        self.textColor = textColor
        self.backgroundColor = backgroundColor
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        spaceId = try container.required(UUID.self, forKey: .spaceId)
        name = container.lenient(String.self, forKey: .name) ?? ""
        order = container.order(forKey: .order)
        isCollapsed = container.lenient(Bool.self, forKey: .isCollapsed) ?? false
        parentId = container.lenient(UUID.self, forKey: .parentId)
        icon = container.lenient(String.self, forKey: .icon)
        textColor = container.lenient(String.self, forKey: .textColor)
        backgroundColor = container.lenient(String.self, forKey: .backgroundColor)
    }
}

/// Placement of a synced tab; any other value makes the record ignored.
public nonisolated enum SyncTabPlace: String, Codable, Sendable {
    case favorite
    case pinned
    case today
}

/// Fields of a tab (`SYNC.md` § 2.1): original address and title of a favorite or a pinned tab, and the name the user
/// gave it (`customTitle`, never empty: nil for the page's title); `profileId` for a favorite, `spaceId` for a pinned
/// tab. Only http and https addresses travel: any other makes the record ignored. `today` is only read, from older
/// versions, to be ignored (§ 2.4).
public nonisolated struct SyncTabFields: Codable, Equatable, Sendable {
    public var place: SyncTabPlace
    public var url: URL?
    public var title: String?
    public var customTitle: String?
    public var order: Double
    public var profileId: UUID?
    public var spaceId: UUID?
    public var folderId: UUID?

    public init(
        place: SyncTabPlace,
        url: URL?,
        title: String?,
        customTitle: String? = nil,
        order: Double,
        profileId: UUID? = nil,
        spaceId: UUID? = nil,
        folderId: UUID? = nil,
    ) {
        self.place = place
        self.url = url
        self.title = title
        self.customTitle = customTitle
        self.order = order
        self.profileId = profileId
        self.spaceId = spaceId
        self.folderId = folderId
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        place = try container.required(SyncTabPlace.self, forKey: .place)
        profileId = container.lenient(UUID.self, forKey: .profileId)
        spaceId = container.lenient(UUID.self, forKey: .spaceId)
        guard place == .favorite ? profileId != nil : spaceId != nil else {
            throw DecodingError.valueNotFound(UUID.self, .init(codingPath: decoder.codingPath, debugDescription: "Missing parent"))
        }
        if try !container.contains(.url) || container.decodeNil(forKey: .url) {
            url = nil
        } else {
            let address = try container.required(String.self, forKey: .url)
            guard let url = URL(string: address), SyncWebURL.isWeb(url) else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Not a web address"))
            }
            self.url = url
        }
        title = container.lenient(String.self, forKey: .title)
        customTitle = container.lenient(String.self, forKey: .customTitle).flatMap { $0.isEmpty ? nil : $0 }
        order = container.order(forKey: .order)
        folderId = container.lenient(UUID.self, forKey: .folderId)
    }
}
