import Foundation
import MatchaCore

/// Texts of the periods of “Clear History…”.
public extension HistoryPeriod {
    var title: LocalizedStringResource {
        switch self {
        case .lastHour: LocalizedStringResource("The Last Hour", bundle: .module, comment: "Clear History: period")
        // Key distinct from the list's “Today” header.
        case .today:
            LocalizedStringResource(
                "Clear History Today",
                defaultValue: "Today",
                bundle: .module,
                comment: "Clear History: period since midnight",
            )
        case .todayAndYesterday: LocalizedStringResource("Today and Yesterday", bundle: .module, comment: "Clear History: period")
        case .allHistory: LocalizedStringResource("All History", bundle: .module, comment: "Clear History: period")
        }
    }
}
