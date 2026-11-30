/// A message posted by a script of the app, from its own world only (WB2): the engine never delivers one from the
/// page's world.
public struct PageScriptMessage {
    /// What the script posted, as JSON-like values (dictionaries, arrays, strings, numbers, booleans); never trusted
    /// as such: each recipient checks it.
    public let body: Any
    /// The frame whose script posted it (WB1).
    public let frame: PageFrame
    /// The page that holds the frame; nil if the engine's page isn't one of the app's (or is gone).
    public let page: (any ScriptablePage)?

    public init(
        body: Any,
        frame: PageFrame,
        page: (any ScriptablePage)? = nil,
    ) {
        self.body = body
        self.frame = frame
        self.page = page
    }
}

/// Answer to a message that waits for one: the value settles the script's promise, a refusal rejects it.
public struct PageScriptReply: Sendable {
    private let answer: @MainActor @Sendable (Any?, String?) -> Void

    public init(_ answer: @escaping @MainActor @Sendable (Any?, String?) -> Void) {
        self.answer = answer
    }

    public func callAsFunction(_ value: Any?) {
        answer(value, nil)
    }

    public func refuse(_ reason: String) {
        answer(nil, reason)
    }
}

/// Recipient of the messages of a script of the app.
public protocol PageScriptMessageHandler: AnyObject {
    func receive(_ message: PageScriptMessage)
}

/// Recipient of messages that wait for an answer (the script gets a promise).
public protocol PageScriptReplyingHandler: AnyObject {
    func receive(_ message: PageScriptMessage, reply: PageScriptReply)
}
