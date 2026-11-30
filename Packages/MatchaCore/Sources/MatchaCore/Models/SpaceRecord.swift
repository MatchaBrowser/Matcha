import Foundation
import SwiftData

/// Saved Space: its pinned and today tabs, its folders, its theme.
@Model
public final class SpaceRecord {
    public var id = UUID()
    public var name = ""
    /// The Space's icon (`SidebarIcon.spaceSymbol`): an SF Symbol name, or “emoji:<emoji>”.
    public var symbol = "circle.fill"
    /// Encoded theme (`SpaceTheme`, task 3.4); nil for the default theme.
    public var themeData: Data?
    public var order = 0
    public var profile: ProfileRecord?
    @Relationship(deleteRule: .cascade, inverse: \TabRecord.space) public var tabs: [TabRecord]? = []
    @Relationship(deleteRule: .cascade, inverse: \FolderRecord.space) public var folders: [FolderRecord]? = []

    public init(id: UUID = UUID(), name: String, symbol: String = "circle.fill", order: Int = 0, profile: ProfileRecord? = nil) {
        self.id = id
        self.name = name
        self.symbol = symbol
        self.order = order
        self.profile = profile
    }

    /// Icon read from `symbol` (unreadable: the circle); writing it replaces it.
    public var icon: SidebarIcon {
        get { SidebarIcon(spaceSymbol: symbol) }
        set { symbol = newValue.spaceSymbol }
    }
}
