import Foundation

/// History address, all visits grouped.
public nonisolated struct HistoryEntry: Equatable, Sendable {
    public let url: URL
    /// Last known non-empty title of the page.
    public let title: String?
    public let visitCount: Int
    public let lastVisit: Date

    public init(
        url: URL,
        title: String? = nil,
        visitCount: Int,
        lastVisit: Date,
    ) {
        self.url = url
        self.title = title
        self.visitCount = visitCount
        self.lastVisit = lastVisit
    }
}

/// History as seen by the bar (task 5.5): addresses grouped by URL that match `query` (`CommandMatcher`), the best
/// `limit` of them, hence a superset of what the bar keeps. Never read for a private session.
@MainActor
public protocol HistorySource: AnyObject {
    func entries(matching query: CommandQuery, limit: Int) async -> [HistoryEntry]
}
