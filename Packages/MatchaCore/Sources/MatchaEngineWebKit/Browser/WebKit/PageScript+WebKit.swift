import MatchaCore
import MatchaMac
import WebKit

public extension ScriptWorld {
    /// WebKit's world of this name: WebKit gives the same object for the same name.
    var contentWorld: WKContentWorld {
        .world(name: name)
    }
}

public extension WKUserScript {
    convenience init(_ script: PageScript) {
        // The app's worlds get the bridge to their recipients (`PageScriptBridge`), the page's never.
        let (world, source): (WKContentWorld, String) = switch script.world {
        case let .app(world): (world.contentWorld, WebKitScriptBridge.prefixed(script.source))
        case .page: (.page, script.source)
        }
        let time: WKUserScriptInjectionTime = switch script.injection {
        case .documentStart: .atDocumentStart
        case .documentEnd: .atDocumentEnd
        }
        self.init(source: source, injectionTime: time, forMainFrameOnly: script.mainFrameOnly, in: world)
    }
}

extension WKUserContentController: PageScriptInstalling {
    public func install(_ script: PageScript) {
        addUserScript(WKUserScript(script))
    }

    public func receiveMessages(named name: String, in world: ScriptWorld, with handler: any PageScriptMessageHandler) {
        add(ScriptMessageBridge(handler), contentWorld: world.contentWorld, name: name)
    }

    public func receiveMessagesWithReply(named name: String, in world: ScriptWorld, with handler: any PageScriptReplyingHandler) {
        addScriptMessageHandler(ReplyingScriptMessageBridge(handler), contentWorld: world.contentWorld, name: name)
    }

    public func stopReceivingMessages(named name: String, in world: ScriptWorld) {
        removeScriptMessageHandler(forName: name, contentWorld: world.contentWorld)
    }

    /// Only WebKit's lists: another engine's are never given to a WebKit page.
    public func addContentRules(_ rules: any CompiledContentRules) {
        if let list = rules as? WKContentRuleList {
            add(list)
        }
    }

    public func removeContentRules(_ rules: any CompiledContentRules) {
        if let list = rules as? WKContentRuleList {
            remove(list)
        }
    }
}

extension WKWebView: PageScriptRunning {
    public func callScript(_ body: String, arguments: [String: Any], in frame: PageFrame?, world: ScriptWorld) async throws -> Any? {
        var info: WKFrameInfo?
        if let frame {
            guard let handle = frame.handle as? WKFrameInfo else {
                throw PageScriptError.foreignFrame
            }
            info = handle
        }
        return try await callAsyncJavaScript(
            WebKitScriptBridge.prefixed(body),
            arguments: arguments,
            in: info,
            contentWorld: world.contentWorld,
        )
    }
}

extension BrowserWebView: ScriptablePage {}
