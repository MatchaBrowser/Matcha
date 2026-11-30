import MatchaCore
import MatchaMac
import WebKit

/// WebKit's recipient of a script's messages, handed over in the engine's terms (`PageScriptMessage`). WebKit keeps
/// it, and it keeps the app's recipient.
public final class ScriptMessageBridge: NSObject, WKScriptMessageHandler {
    private let handler: any PageScriptMessageHandler

    public init(_ handler: any PageScriptMessageHandler) {
        self.handler = handler
    }

    public func userContentController(_: WKUserContentController, didReceive message: WKScriptMessage) {
        handler.receive(PageScriptMessage(message))
    }
}

/// Same, for the messages that wait for an answer.
public final class ReplyingScriptMessageBridge: NSObject, WKScriptMessageHandlerWithReply {
    private let handler: any PageScriptReplyingHandler

    public init(_ handler: any PageScriptReplyingHandler) {
        self.handler = handler
    }

    public func userContentController(
        _: WKUserContentController,
        didReceive message: WKScriptMessage,
        replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void,
    ) {
        handler.receive(PageScriptMessage(message), reply: PageScriptReply(replyHandler))
    }
}

public extension PageScriptMessage {
    init(_ message: WKScriptMessage) {
        self.init(body: message.body, frame: PageFrame(message.frameInfo), page: message.webView as? any ScriptablePage)
    }
}
