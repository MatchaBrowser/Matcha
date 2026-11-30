import Foundation
import MatchaCore
import MatchaMac
import WebKit

extension WKContentRuleList: CompiledContentRules {}

extension WKContentRuleListStore: ContentRuleListStoring {
    public var format: ContentRuleFormat {
        .webKitJSON
    }

    public func isTooManyRules(_ error: any Error) -> Bool {
        ContentRuleListError.isTooManyRules(error)
    }

    public func failureMessage(of error: any Error) -> String {
        ContentRuleListError.message(of: error)
    }

    public func lookUp(_ identifier: String) async -> WKContentRuleList? {
        // A missing list, or one compiled by another WebKit version, is an error: it must be recompiled.
        try? await contentRuleList(forIdentifier: identifier)
    }

    /// WebKit compiles on its own queue, off the main thread; the result comes back on the main thread.
    public func compile(_ identifier: String, rules: String) async throws -> WKContentRuleList {
        guard let list = try await compileContentRuleList(forIdentifier: identifier, encodedContentRuleList: rules) else {
            throw WKError(.contentRuleListStoreCompileFailed)
        }
        return list
    }

    public func identifiers() async -> [String] {
        await availableIdentifiers() ?? []
    }

    public func remove(_ identifier: String) async throws {
        try await removeContentRuleList(forIdentifier: identifier)
    }
}

/// Blocklist compilation errors.
public nonisolated enum ContentRuleListError {
    /// True if WebKit refused a list because it has too many rules (`WKError.contentRuleListStoreCompileFailed`,
    /// message “Rule list compilation failed: Too many rules in JSON array.” under `NSHelpAnchorErrorKey`): it is
    /// then split.
    public static func isTooManyRules(_ error: any Error) -> Bool {
        let error = error as NSError
        guard error.domain == WKError.errorDomain, error.code == WKError.Code.contentRuleListStoreCompileFailed.rawValue else {
            return false
        }
        let message = error.userInfo[NSHelpAnchorErrorKey] as? String ?? ""
        return message.localizedCaseInsensitiveContains("too many rules")
    }

    /// WebKit's message about a refused compilation (invalid rule…), for the log; otherwise the error's domain and
    /// code, never its description, which can hold a path (review SV6).
    public static func message(of error: any Error) -> String {
        (error as NSError).userInfo[NSHelpAnchorErrorKey] as? String ?? error.logSummary
    }
}
