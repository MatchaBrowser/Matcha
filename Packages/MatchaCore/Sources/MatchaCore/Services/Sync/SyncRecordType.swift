import Foundation

/// Type of a synced record (task 7.4, `SYNC.md` § 2.1). The order of the cases is the one in which a received batch is
/// applied (§ 2.3, `applyRank`): profiles, Spaces, folders, tabs, extensions, settings, site decisions, zooms, folders of
/// notes, notes, tabs of the other Macs. Pure type.
public nonisolated enum SyncRecordType: String, CaseIterable, Codable, Sendable {
    case profile
    case space
    case folder
    case tab
    case webExtension = "extension"
    case setting
    case sitePermission
    case siteZoom
    case noteFolder
    case note
    case deviceTabs

    /// Version of the field format of this type, written in each content (`schema`).
    public var schema: Int {
        1
    }

    /// The fields this version of Matcha knows for this type (`SYNC.md` § 2.1): without a baseline, they all replace
    /// the received ones, absent ones included, and the others are kept (review SY1). Checked against the field types
    /// by `SyncFieldMergeTests`.
    public var fieldKeys: Set<String> {
        switch self {
        case .profile: ["name", "order"]
        case .space: ["name", "symbol", "theme", "order", "profileId"]
        case .folder: ["name", "order", "isCollapsed", "spaceId", "parentId", "icon", "textColor", "backgroundColor"]
        case .tab: ["place", "url", "title", "customTitle", "order", "profileId", "spaceId", "folderId"]
        case .webExtension: Self.extensionFieldKeys
        case .setting: ["key", "value"]
        case .sitePermission: ["origin", "kind", "decision", "profileId"]
        case .siteZoom: ["site", "level"]
        case .noteFolder: ["name", "order", "profileId", "parentId"]
        case .note: ["title", "content", "profileId", "folderId", "link", "createdAt", "updatedAt"]
        case .deviceTabs: ["deviceId", "name", "spaces"]
        }
    }

    private static let extensionFieldKeys: Set<String> = [
        "identifier", "name", "version", "source", "isEnabled", "allowsPrivateWindows", "showsButton", "grantedPermissions",
        "deniedPermissions", "grantedMatchPatterns", "deniedMatchPatterns",
    ]

    /// Rank in the application order: a parent comes before what it contains.
    public var applyRank: Int {
        Self.allCases.firstIndex(of: self) ?? Self.allCases.count
    }
}
