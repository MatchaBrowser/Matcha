import Foundation

/// Tab imported from another browser (tasks 7.1 and 7.2): its address, its title, and the name the user gave it there
/// (nil: the page's title). Pure type.
public nonisolated struct ImportedTab: Equatable, Sendable {
    public var title: String
    public var url: URL
    public var customTitle: String?

    public init(
        title: String,
        url: URL,
        customTitle: String? = nil,
    ) {
        self.title = title
        self.url = url
        self.customTitle = customTitle
    }
}

/// Imported item: a tab, or a folder and its content, in the original order. Pure type.
public indirect nonisolated enum ImportNode: Equatable, Sendable {
    case tab(ImportedTab)
    case folder(name: String, children: [ImportNode])

    /// Number of tabs, folders included.
    public static func tabCount(of nodes: [ImportNode]) -> Int {
        nodes.reduce(0) { count, node in
            switch node {
            case .tab: count + 1
            case let .folder(_, children): count + tabCount(of: children)
            }
        }
    }

    /// Number of folders, subfolders included.
    public static func folderCount(of nodes: [ImportNode]) -> Int {
        nodes.reduce(0) { count, node in
            switch node {
            case .tab: count
            case let .folder(_, children): count + 1 + folderCount(of: children)
            }
        }
    }

    /// Tabs only, folders flattened, in order.
    public static func flattenedTabs(of nodes: [ImportNode]) -> [ImportedTab] {
        nodes.flatMap { node -> [ImportedTab] in
            switch node {
            case let .tab(tab): [tab]
            case let .folder(_, children): flattenedTabs(of: children)
            }
        }
    }
}
