/// Where the scripts of the app and their recipients are hooked: the scripts of a page's configuration (WebKit's
/// content controller). Recipients only go in a world of the app's own (WB2).
public protocol PageScriptInstalling: AnyObject {
    /// Injects `script` into the next documents of the pages.
    func install(_ script: PageScript)
    /// Hands the messages posted to `name` in `world` to `handler`, which the engine keeps.
    func receiveMessages(named name: String, in world: ScriptWorld, with handler: any PageScriptMessageHandler)
    /// Same, for messages that wait for an answer.
    func receiveMessagesWithReply(named name: String, in world: ScriptWorld, with handler: any PageScriptReplyingHandler)
    /// Removes the recipient of `name` in `world`: from now on, the scripts can't post to it.
    func stopReceivingMessages(named name: String, in world: ScriptWorld)
    /// Blocks what `rules` describe in the next loads of the pages (the blocker, task 6.2).
    func addContentRules(_ rules: any CompiledContentRules)
    func removeContentRules(_ rules: any CompiledContentRules)
}

/// A page where the app runs functions of its own scripts.
public protocol PageScriptRunning: AnyObject {
    /// Runs `body` as the body of an async function whose variables are `arguments`, in `frame` (nil: the main
    /// frame) and in the app's `world` (WB2: never the page's). Throws if the frame is gone, belongs to another engine,
    /// or the function throws; returns what it returns, as JSON-like values.
    func callScript(_ body: String, arguments: [String: Any], in frame: PageFrame?, world: ScriptWorld) async throws -> Any?
}

/// A page of the app's tabs: runs its scripts, and knows who receives their messages.
public protocol ScriptablePage: PageScriptRunning {
    var scriptRecipients: PageScriptRecipients { get }
}

/// A script call that the engine refused before running it.
public nonisolated enum PageScriptError: Error {
    /// The frame was given by another engine: never run elsewhere (in the main frame, say) instead.
    case foreignFrame
}
