import CEFBridge
import Foundation
import MatchaCore

/// The app's scripts and recipients of CEF pages (task 15.5): kept here, installed in each page made from their
/// configuration by its `CEFScriptSession`, in worlds of the app's own.
@MainActor
final class CEFPageScripts: PageScriptInstalling {
    private struct Recipient: Hashable {
        let name: String
        let world: ScriptWorld
    }

    private enum Handler {
        case posting(any PageScriptMessageHandler)
        case replying(any PageScriptReplyingHandler)
    }

    private(set) var scripts: [PageScript] = []
    private var handlers: [Recipient: Handler] = [:]
    private var ruleLists: [ContentFilter] = []
    private let sessions = NSHashTable<CEFScriptSession>.weakObjects()

    func attach(_ session: CEFScriptSession) {
        sessions.add(session)
        filterRequests(of: session)
    }

    func recipients(in world: ScriptWorld) -> [String] {
        handlers.keys.filter { $0.world == world }.map(\.name).sorted()
    }

    /// Worlds whose scripts send messages from each document.
    var talkingWorlds: Set<ScriptWorld> {
        Set(scripts.compactMap { script in
            guard case let .app(world) = script.world, !recipients(in: world).isEmpty else {
                return nil
            }
            return world
        })
    }

    func deliver(_ message: PageScriptMessage, to name: String, in world: ScriptWorld, reply: PageScriptReply) {
        switch handlers[Recipient(name: name, world: world)] {
        case let .posting(handler):
            handler.receive(message)
            // A script that waits for an answer gets none, at once (as with WebKit).
            reply(nil)
        case let .replying(handler): handler.receive(message, reply: reply)
        case nil: reply.refuse("No recipient")
        }
    }

    // MARK: PageScriptInstalling

    func install(_ script: PageScript) {
        scripts.append(script)
        sessions.allObjects.forEach { $0.install(script) }
    }

    func receiveMessages(named name: String, in world: ScriptWorld, with handler: any PageScriptMessageHandler) {
        set(.posting(handler), for: Recipient(name: name, world: world))
    }

    func receiveMessagesWithReply(named name: String, in world: ScriptWorld, with handler: any PageScriptReplyingHandler) {
        set(.replying(handler), for: Recipient(name: name, world: world))
    }

    func stopReceivingMessages(named name: String, in world: ScriptWorld) {
        set(nil, for: Recipient(name: name, world: world))
    }

    /// The scripts already installed know their world's recipients: they are installed again.
    private func set(_ handler: Handler?, for recipient: Recipient) {
        let changes = (handlers[recipient] == nil) != (handler == nil)
        handlers[recipient] = handler
        if changes {
            sessions.allObjects.forEach { $0.reinstall() }
        }
    }

    // The blocker: CEF asks about each request of the pages.

    func addContentRules(_ rules: any CompiledContentRules) {
        (rules as? ContentFilter).map { ruleLists.append($0) }
        sessions.allObjects.forEach(filterRequests)
    }

    func removeContentRules(_ rules: any CompiledContentRules) {
        ruleLists.removeAll { $0 === rules }
        sessions.allObjects.forEach(filterRequests)
    }

    func siteScript(for url: URL) -> String? {
        ruleLists.lazy.compactMap { $0.script(for: url.absoluteString) }.first
    }

    private func filterRequests(of session: CEFScriptSession) {
        guard !ruleLists.isEmpty else {
            session.view.requestFilter = nil
            return
        }
        session.view.requestFilter = { [ruleLists] request in
            let asked = ContentRequest(
                url: request.url,
                documentURL: request.documentURL,
                kind: ContentRequest.Kind(rawValue: request.kind) ?? .other,
                isInMainFrame: request.isInMainFrame,
            )
            return ruleLists.contains { $0.blocks(asked) }
        }
    }
}
