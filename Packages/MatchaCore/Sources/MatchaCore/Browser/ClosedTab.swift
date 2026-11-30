import Foundation

/// A tab the user closed (audit H2), as ⇧⌘T brings it back: its page and history (`StoredTab`), its section and its
/// rank there. Pure type.
public nonisolated struct ClosedTab: Sendable {
    public let stored: StoredTab
    public let place: TabPlace
    /// Rank among the today tabs; nil for a pinned tab or a favorite (it comes back at the end of its section).
    public let todayIndex: Int?

    public init(
        stored: StoredTab,
        place: TabPlace,
        todayIndex: Int? = nil,
    ) {
        self.stored = stored
        self.place = place
        self.todayIndex = todayIndex
    }
}

/// Tabs closed together: one tab (⌘W), or all those of “Clear” or “Close Other Tabs”, which come back together.
/// Pure type.
public nonisolated struct ClosedTabGroups: Sendable {
    /// Groups kept, the oldest go first.
    public static let maximumCount = 20

    public private(set) var groups: [[ClosedTab]] = []

    public init(
        groups: [[ClosedTab]] = [],
    ) {
        self.groups = groups
    }

    public var isEmpty: Bool {
        groups.isEmpty
    }

    /// Number of tabs that ⇧⌘T would bring back.
    public var lastCount: Int {
        groups.last?.count ?? 0
    }

    public mutating func append(_ group: [ClosedTab]) {
        guard !group.isEmpty else {
            return
        }
        groups.append(group)
        if groups.count > Self.maximumCount {
            groups.removeFirst(groups.count - Self.maximumCount)
        }
    }

    public mutating func popLast() -> [ClosedTab]? {
        groups.popLast()
    }
}
