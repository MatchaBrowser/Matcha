import Foundation
import MatchaCore

/// What the sources know about the current opening.
public nonisolated struct CommandContext: Equatable, Sendable {
    public var isPrivate = false
    public var showsSearchSuggestions = false
    /// Engine asked for suggestions; nil: the search engine of the query (review A7).
    public var suggestionEngine: SearchEngine?

    public init(
        isPrivate: Bool = false,
        showsSearchSuggestions: Bool = false,
        suggestionEngine: SearchEngine? = nil,
    ) {
        self.isPrivate = isPrivate
        self.showsSearchSuggestions = showsSearchSuggestions
        self.suggestionEngine = suggestionEngine
    }

    /// Engine suggestions allowed: setting enabled and window not private.
    public var allowsSuggestions: Bool {
        showsSearchSuggestions && !isPrivate
    }
}
