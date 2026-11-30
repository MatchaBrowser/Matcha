import Foundation
import SwiftData

/// Saved folder of pinned tabs. Its order is sorted together with that of the tabs in the same container.
@Model
public final class FolderRecord {
    public var id = UUID()
    public var name = ""
    public var order = 0
    public var isCollapsed = false
    /// Chosen icon (`SidebarIcon.storedValue`): “symbol:<SF Symbol name>” or “emoji:<emoji>”; nil: the default
    /// icon.
    public var iconValue: String?
    /// Colors of the row's name and background, “#RRGGBB” (sRGB); nil: the system's.
    public var textColorHex: String?
    public var backgroundColorHex: String?
    public var space: SpaceRecord?
    /// Parent folder; nil at the root of the pinned tabs.
    public var parent: FolderRecord?
    @Relationship(deleteRule: .cascade, inverse: \FolderRecord.parent) public var children: [FolderRecord]? = []
    @Relationship(deleteRule: .nullify, inverse: \TabRecord.folder) public var tabs: [TabRecord]? = []

    public init(id: UUID = UUID(), name: String, order: Int = 0, isCollapsed: Bool = false) {
        self.id = id
        self.name = name
        self.order = order
        self.isCollapsed = isCollapsed
    }

    /// Appearance read from the saved fields (unreadable: default values); writing it replaces them.
    public var appearance: FolderAppearance {
        get { FolderAppearance(storedIcon: iconValue, textColorHex: textColorHex, backgroundColorHex: backgroundColorHex) }
        set {
            iconValue = newValue.storedIcon
            textColorHex = newValue.storedTextColor
            backgroundColorHex = newValue.storedBackgroundColor
        }
    }
}
