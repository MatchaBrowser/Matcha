import Foundation
import MatchaCore

public nonisolated struct HistorySection: Identifiable, Hashable, Sendable {
    public let day: HistoryDay
    /// Start of the day.
    public let start: Date
    /// From the most recent to the oldest.
    public let rows: [HistoryRow]

    public init(
        day: HistoryDay,
        start: Date,
        rows: [HistoryRow],
    ) {
        self.day = day
        self.start = start
        self.rows = rows
    }

    public var id: Date {
        start
    }
}
