import Foundation
import MatchaCore

/// Row of the history window: an address visited on a given day, with all its visits of that day merged.
public nonisolated struct HistoryRow: Identifiable, Hashable, Sendable {
    /// “<start of day>|<address key>”.
    public let id: String
    public let url: URL
    /// Last title of the address, otherwise its readable address.
    public let title: String
    /// Domain without “www.”, or file name (`AddressDisplay.short`).
    public let host: String
    /// Last visit of that day.
    public let lastVisit: Date
    /// Visits of that day, deleted with the row.
    public let visitIDs: [UUID]

    public init(
        id: String,
        url: URL,
        title: String,
        host: String,
        lastVisit: Date,
        visitIDs: [UUID],
    ) {
        self.id = id
        self.url = url
        self.title = title
        self.host = host
        self.lastVisit = lastVisit
        self.visitIDs = visitIDs
    }
}
