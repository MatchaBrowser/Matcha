import MatchaCore

/// The app's scripts and recipients of CEF pages, kept until task 15.5 installs them in a world of the app's own (the
/// DevTools protocol, prototype 15.1). Until then the engine says it has no isolated worlds, and the core installs
/// nothing (`TabPageScripts`).
@MainActor
final class CEFPageScripts: PageScriptInstalling {
    private(set) var scripts: [PageScript] = []
    private var handlers: [String: any PageScriptMessageHandler] = [:]
    private var replyingHandlers: [String: any PageScriptReplyingHandler] = [:]

    private static func key(_ name: String, _ world: ScriptWorld) -> String {
        "\(world.name)/\(name)"
    }

    func install(_ script: PageScript) {
        scripts.append(script)
    }

    func receiveMessages(named name: String, in world: ScriptWorld, with handler: any PageScriptMessageHandler) {
        handlers[Self.key(name, world)] = handler
    }

    func receiveMessagesWithReply(named name: String, in world: ScriptWorld, with handler: any PageScriptReplyingHandler) {
        replyingHandlers[Self.key(name, world)] = handler
    }

    func stopReceivingMessages(named name: String, in world: ScriptWorld) {
        handlers[Self.key(name, world)] = nil
        replyingHandlers[Self.key(name, world)] = nil
    }

    func addContentRules(_: any CompiledContentRules) {}

    func removeContentRules(_: any CompiledContentRules) {}
}
