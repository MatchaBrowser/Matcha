import CEFBridge
import Foundation
import MatchaCore

/// A world of a document where a script of the app runs: what a message's frame is for CEF (`CEFFrameHandle`).
struct CEFScriptContext {
    /// DevTools session of the frame's process; empty: the page's own.
    let session: String
    let identifier: Int
    let world: ScriptWorld
    /// Drawn by the document (`CEFScriptBridge`): another document can take the same identifier.
    let token: String
}

/// The app's scripts in one page, through the DevTools protocol (the only way CEF offers isolated worlds, prototype
/// 15.1). `Runtime.enable` is never sent: websites can tell it and take the browser for a robot, and Chromium would keep
/// everything they log. Without it, a function can only be exposed in a world that exists: each document is connected
/// once the protocol reports it, and its messages wait until then. Frames of other sites live in other processes: each has
/// its own session.
@MainActor
final class CEFScriptSession {
    /// A world connected to the app, by the name of its function.
    private struct Connection {
        let session: String
        let frame: String
        let identifier: Int
        let world: ScriptWorld
        /// Its frame shows another document: kept for the last messages of the one leaving.
        var isLeaving = false
    }

    let view: MCEFBrowserView
    let scripts: CEFPageScripts
    /// Sessions set up, the page's (empty) first, with the identifiers of the scripts installed there.
    private var installed: [String: [String]] = [:]
    private var connections: [String: Connection] = [:]
    private var lastConnection = 0
    private lazy var siteScripts = CEFSiteScripts { [weak self] method, parameters, session, completion in
        self?.send(method, parameters, in: session, then: completion)
    }

    /// Told where each document keeps its storage.
    private let storageKeys: CEFStorageKeys?

    init(view: MCEFBrowserView, scripts: CEFPageScripts, storageKeys: CEFStorageKeys?) {
        self.storageKeys = storageKeys
        self.view = view
        self.scripts = scripts
        scripts.attach(self)
    }

    /// Installs everything in the page, then `completion`: the first address must wait for it.
    func start(then completion: @escaping @MainActor () -> Void) {
        setUp("", then: completion)
    }

    func install(_ script: PageScript) {
        installed.keys.forEach { install(script, in: $0, immediately: false) }
    }

    /// The page is about to load `url`, its lists being set: the blocker's script for that website.
    func prepareSite(_ url: URL, isMainFrame: Bool) {
        siteScripts.prepare(scripts.siteScript(for: url), isMainFrame: isMainFrame, sessions: installed.keys)
    }

    func reinstall() {
        for (session, identifiers) in installed {
            identifiers.forEach { send("Page.removeScriptToEvaluateOnNewDocument", ["identifier": $0], in: session) }
            installed[session] = []
            scripts.scripts.forEach { install($0, in: session, immediately: false) }
        }
    }

    private func setUp(_ session: String, then completion: @escaping @MainActor () -> Void = {}) {
        installed[session] = []
        // Only frames: workers never get the app's scripts. Never paused: a paused frame stays so (prototype 15.1).
        send("Target.setAutoAttach", [
            "autoAttach": true, "waitForDebuggerOnStart": false, "flatten": true,
            "filter": [["type": "iframe", "exclude": false], ["exclude": true]],
        ], in: session)
        send("Page.enable", in: session)
        scripts.scripts.forEach { install($0, in: session, immediately: true) }
        siteScripts.setUp(session)
        // Answered after everything before it; the documents already there are connected.
        send("Page.getFrameTree", in: session) { [weak self] result in
            completion()
            (result?["frameTree"] as? [String: Any]).map { self?.connectFrames(of: $0, in: session) }
        }
    }

    /// `immediately`: in the documents already there too (a frame reported after it started, a window's first page).
    private func install(_ script: PageScript, in session: String, immediately: Bool) {
        var parameters: [String: Any] = ["runImmediately": immediately]
        var recipients: [String] = []
        if case let .app(world) = script.world {
            parameters["worldName"] = world.name
            recipients = scripts.recipients(in: world)
        }
        parameters["source"] = CEFScriptBridge.installed(script, recipients: recipients)
        send("Page.addScriptToEvaluateOnNewDocument", parameters, in: session) { [weak self] result in
            (result?["identifier"] as? String).map { self?.installed[session]?.append($0) }
        }
    }

    func send(
        _ method: String,
        _ parameters: [String: Any] = [:],
        in session: String,
        then completion: @escaping @MainActor ([String: Any]?) -> Void = { _ in },
    ) {
        view.runDevToolsMethod(method, parameters: parameters, session: session) { result in
            MainActor.assumeIsolated { completion(result) }
        }
    }

    // MARK: Events

    func receive(_ method: String, parameters: [String: Any], session: String, from page: CEFPage) {
        switch method {
        case "Target.attachedToTarget":
            let target = parameters["targetInfo"] as? [String: Any]
            if target?["type"] as? String == "iframe", let frame = parameters["sessionId"] as? String {
                setUp(frame)
            }
        case "Target.detachedFromTarget":
            let gone = parameters["sessionId"] as? String
            gone.map { _ = installed.removeValue(forKey: $0) }
            connections = connections.filter { $0.value.session != gone }
        case "Page.frameNavigated", "Page.documentOpened":
            if let document = parameters["frame"] as? [String: Any], let frame = document["id"] as? String {
                leave(frame)
                noteStorage(of: document, in: session)
                connect(frame, in: session)
            }
        case "Page.frameStoppedLoading":
            (parameters["frameId"] as? String).map { noteStorage(ofFrame: $0, in: session) }
        case "Page.frameDetached":
            if let frame = parameters["frameId"] as? String {
                leave(frame)
            }
        case "Runtime.bindingCalled":
            receiveMessage(parameters, from: page)
        default:
            break
        }
    }

    private func receiveMessage(_ parameters: [String: Any], from page: CEFPage) {
        guard let connection = (parameters["name"] as? String).flatMap({ connections[$0] }),
              let message = (parameters["payload"] as? String).flatMap(CEFBridgeMessage.init(payload:))
        else {
            return
        }
        let context = CEFScriptContext(
            session: connection.session,
            identifier: connection.identifier,
            world: connection.world,
            token: message.token,
        )
        let frame = PageFrame(
            isMainFrame: message.isMainFrame,
            origin: message.origin,
            url: message.url,
            handle: CEFFrameHandle(context: context),
        )
        let reply = PageScriptReply { [weak self] value, refusal in
            self?.settle(message.id, value: value, refusal: refusal, in: context)
        }
        let body = PageScriptMessage(body: message.body, frame: frame, page: page)
        scripts.deliver(body, to: message.recipient, in: connection.world, reply: reply)
    }

    // MARK: Connections

    private func connectFrames(of tree: [String: Any], in session: String) {
        if let document = tree["frame"] as? [String: Any], let frame = document["id"] as? String {
            noteStorage(of: document, in: session)
            if !session.isEmpty {
                // Reported late: it may have loaded already.
                noteStorage(ofFrame: frame, in: session)
            }
            connect(frame, in: session)
        }
        (tree["childFrames"] as? [[String: Any]])?.forEach { connectFrames(of: $0, in: session) }
    }

    /// The page's main document keeps its storage under its own origin. Chromium can't be asked yet: a document is reported
    /// before the browser's process has moved on from the one before.
    private func noteStorage(of document: [String: Any], in session: String) {
        if session.isEmpty, document["parentId"] == nil, let origin = document["securityOrigin"] as? String {
            storageKeys?.insert("\(origin)/")
        }
    }

    /// A frame's storage depends on the websites around it: Chromium says where it is, once the frame has loaded.
    private func noteStorage(ofFrame frame: String, in session: String) {
        guard let storageKeys else {
            return
        }
        send("Storage.getStorageKey", ["frameId": frame], in: session) { result in
            (result?["storageKey"] as? String).map(storageKeys.insert)
        }
    }

    private func connect(_ frame: String, in session: String) {
        for world in scripts.talkingWorlds {
            send("Page.createIsolatedWorld", ["frameId": frame, "worldName": world.name], in: session) { [weak self] result in
                (result?["executionContextId"] as? Int).map { self?.connect($0, of: frame, in: session, world: world) }
            }
        }
    }

    /// Gives the world `identifier` its function to the app, unless it has it.
    func connect(_ identifier: Int, of frame: String, in session: String, world: ScriptWorld) {
        let isConnected = connections.values.contains {
            !$0.isLeaving && $0.session == session && $0.frame == frame && $0.identifier == identifier
        }
        guard !isConnected else {
            return
        }
        lastConnection += 1
        let name = "__matcha_\(lastConnection)"
        connections[name] = Connection(session: session, frame: frame, identifier: identifier, world: world)
        send("Runtime.addBinding", ["name": name, "executionContextId": identifier], in: session)
        let source = CEFScriptBridge.source(recipients: scripts.recipients(in: world))
        let connecting = "\(source)globalThis.\(CEFScriptBridge.engineName).connect('\(name)');"
        send("Runtime.evaluate", ["expression": connecting, "contextId": identifier], in: session)
    }

    /// `frame` shows another document, or is gone: its connections last until the next one.
    private func leave(_ frame: String) {
        for (name, connection) in connections where connection.frame == frame {
            if connection.isLeaving {
                connections[name] = nil
                send("Runtime.removeBinding", ["name": name], in: connection.session)
            } else {
                connections[name]?.isLeaving = true
            }
        }
    }
}
