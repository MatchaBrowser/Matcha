import Foundation
import MatchaCore

/// Day of a section in the history window.
public nonisolated enum HistoryDay: Hashable, Sendable {
    case today
    case yesterday
    /// Start of the day.
    case date(Date)
}
