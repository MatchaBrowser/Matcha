import Foundation
import MatchaCore
import MatchaShared
import SwiftData

/// Frozen copy of the folder-related models as they were before their customization (without `iconValue`,
/// `textColorHex`, `backgroundColorHex` on `FolderRecord`), to create an old store in `BrowserSchemaTests`. Same entity
/// names as the app's models (SwiftData names them after the class, without the namespace); the models without
/// relationships, unchanged, are the app's. Do not modify anymore.
public nonisolated enum SchemaBeforeFolderAppearance {
    public static let models: [any PersistentModel.Type] = [
        ProfileRecord.self, SpaceRecord.self, FolderRecord.self, TabRecord.self, SitePermissionRecord.self, HistoryRecord.self,
    ]

    @Model
    public final class ProfileRecord {
        public var id = UUID()
        public var name = ""
        public var order = 0
        @Relationship(deleteRule: .cascade, inverse: \SpaceRecord.profile) var spaces: [SpaceRecord]? = []
        @Relationship(deleteRule: .cascade, inverse: \TabRecord.profile) var favorites: [TabRecord]? = []

        public init(name: String) {
            self.name = name
        }
    }

    @Model
    public final class SpaceRecord {
        public var id = UUID()
        public var name = ""
        public var symbol = "circle.fill"
        public var themeData: Data?
        public var order = 0
        public var profile: ProfileRecord?
        @Relationship(deleteRule: .cascade, inverse: \TabRecord.space) var tabs: [TabRecord]? = []
        @Relationship(deleteRule: .cascade, inverse: \FolderRecord.space) var folders: [FolderRecord]? = []

        public init(name: String, profile: ProfileRecord?) {
            self.name = name
            self.profile = profile
        }
    }

    @Model
    public final class FolderRecord {
        public var id = UUID()
        public var name = ""
        public var order = 0
        public var isCollapsed = false
        public var space: SpaceRecord?
        public var parent: FolderRecord?
        @Relationship(deleteRule: .cascade, inverse: \FolderRecord.parent) var children: [FolderRecord]? = []
        @Relationship(deleteRule: .nullify, inverse: \TabRecord.folder) var tabs: [TabRecord]? = []

        public init(name: String, order: Int, isCollapsed: Bool) {
            self.name = name
            self.order = order
            self.isCollapsed = isCollapsed
        }
    }

    @Model
    public final class TabRecord {
        public var id = UUID()
        public var url: URL?
        public var title: String?
        public var placeValue = "today"
        public var order = 0
        public var lastActivity = Date.now
        public var pinnedURL: URL?
        public var pinnedTitle: String?
        @Attribute(.externalStorage) public var interactionState: Data?
        public var splitGroupID: UUID?
        public var splitFraction = 0.0
        public var space: SpaceRecord?
        public var profile: ProfileRecord?
        public var folder: FolderRecord?

        public init(url: URL?, title: String?, placeValue: String) {
            self.url = url
            self.title = title
            self.placeValue = placeValue
        }
    }
}
