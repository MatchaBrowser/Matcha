/// Format of the blocking rules an engine compiles (`BrowserEngineCapabilities.contentRuleFormat`): the shipped
/// lists are written in one of them.
public nonisolated enum ContentRuleFormat: Hashable, Sendable {
    /// WebKit's content blockers (JSON: `trigger`, `action`).
    case webKitJSON
}

/// A list of blocking rules compiled by the engine, added to or removed from a page's scripts
/// (`PageScriptInstalling.addContentRules`).
public nonisolated protocol CompiledContentRules: AnyObject {}
