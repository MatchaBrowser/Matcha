import Foundation

/// Store of compiled blocklists (task 6.2): the engine's in the app (WebKit: `WKContentRuleListStore`), a fake one in
/// the `BlocklistLoader` tests.
@MainActor
public protocol ContentRuleListStoring {
    associatedtype RuleList

    /// Format of the rules it compiles: the shipped lists are only given to a store of their format.
    var format: ContentRuleFormat { get }
    /// Compiled list `identifier`; nil if it is missing or can no longer be read (format of another engine version).
    func lookUp(_ identifier: String) async -> RuleList?
    /// Compiles `rules` (text in `format`) under `identifier`, replacing a list with the same identifier.
    func compile(_ identifier: String, rules: String) async throws -> RuleList
    /// Identifiers of all the lists in the store.
    func identifiers() async -> [String]
    func remove(_ identifier: String) async throws
    /// True if `error` (from `compile`) refuses a list for having too many rules: it is then split.
    func isTooManyRules(_ error: any Error) -> Bool
    /// The engine's message about a refused compilation (invalid rule…), for the log; never a path (review SV6).
    func failureMessage(of error: any Error) -> String
}
