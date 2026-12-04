import Foundation
import MatchaCore

/// Scripts and recipients of fake pages: a message reaches a recipient only from the world it was hooked in, a world
/// of the app's own (WB2): the page's world reaches none.
@MainActor
public final class FakePageScripts: PageScriptInstalling {
    public private(set) var scripts: [PageScript] = []
    public private(set) var contentRules: [ObjectIdentifier] = []
    private var handlers: [String: any PageScriptMessageHandler] = [:]
    private var replyingHandlers: [String: any PageScriptReplyingHandler] = [:]

    public init() {}

    /// Scripts of a tab's pages: the app's (`TabPageScripts`), as every engine installs them.
    public static func forTabs() -> FakePageScripts {
        let scripts = FakePageScripts()
        TabPageScripts.install(in: scripts, capabilities: FakeBrowserEngine.capabilities)
        return scripts
    }

    private static func key(_ name: String, _ world: ScriptWorld) -> String {
        "\(world.name)/\(name)"
    }

    public func install(_ script: PageScript) {
        scripts.append(script)
    }

    public func receiveMessages(named name: String, in world: ScriptWorld, with handler: any PageScriptMessageHandler) {
        handlers[Self.key(name, world)] = handler
    }

    public func receiveMessagesWithReply(named name: String, in world: ScriptWorld, with handler: any PageScriptReplyingHandler) {
        replyingHandlers[Self.key(name, world)] = handler
    }

    public func stopReceivingMessages(named name: String, in world: ScriptWorld) {
        handlers[Self.key(name, world)] = nil
        replyingHandlers[Self.key(name, world)] = nil
    }

    public func addContentRules(_ rules: any CompiledContentRules) {
        contentRules.append(ObjectIdentifier(rules))
    }

    public func removeContentRules(_ rules: any CompiledContentRules) {
        contentRules.removeAll { $0 == ObjectIdentifier(rules) }
    }

    /// True if a script of `world` can post to `name`: only in the world of the app where it was hooked.
    public func reaches(_ name: String, from world: PageScript.World) -> Bool {
        guard case let .app(world) = world else {
            return false
        }
        return handlers[Self.key(name, world)] != nil || replyingHandlers[Self.key(name, world)] != nil
    }

    /// A script of `world` posts `body` to `name`; `reply` gets the answer of a recipient that answers.
    public func post(
        _ body: Any,
        to name: String,
        from world: PageScript.World,
        message: (Any) -> PageScriptMessage,
        reply: @escaping @MainActor @Sendable (Any?, String?) -> Void = { _, _ in },
    ) {
        guard case let .app(world) = world else {
            return
        }
        if let handler = handlers[Self.key(name, world)] {
            handler.receive(message(body))
        } else if let handler = replyingHandlers[Self.key(name, world)] {
            handler.receive(message(body), reply: PageScriptReply(reply))
        }
    }
}
