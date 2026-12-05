import Foundation

/// The blocker's scripts in a page: those of the websites it shows, in its own world and before its scripts.
@MainActor
final class CEFSiteScripts {
    typealias Send = @MainActor (
        _ method: String,
        _ parameters: [String: Any],
        _ session: String,
        _ completion: @escaping @MainActor ([String: Any]?) -> Void,
    ) -> Void

    private final class Script {
        let source: String
        /// By DevTools session.
        var identifiers: [String: String] = [:]
        var isRemoved = false

        init(source: String) {
            self.source = source
        }
    }

    private var scripts: [Script] = []
    private let send: Send

    init(send: @escaping Send) {
        self.send = send
    }

    /// A document is about to load; `source`: nil without a script for its website. The main one replaces all the others.
    func prepare(_ source: String?, isMainFrame: Bool, sessions: some Sequence<String>) {
        if isMainFrame {
            scripts.filter { $0.source != source }.forEach(remove)
            scripts.removeAll(where: \.isRemoved)
        }
        guard let source, !scripts.contains(where: { $0.source == source }) else {
            return
        }
        let script = Script(source: source)
        scripts.append(script)
        sessions.forEach { install(script, in: $0, immediately: false) }
    }

    /// A frame of another website has its own session, reported after it started.
    func setUp(_ session: String) {
        scripts.forEach { install($0, in: session, immediately: true) }
    }

    private func install(_ script: Script, in session: String, immediately: Bool) {
        let parameters: [String: Any] = ["source": script.source, "runImmediately": immediately]
        send("Page.addScriptToEvaluateOnNewDocument", parameters, session) { [weak self] result in
            guard let identifier = result?["identifier"] as? String else {
                return
            }
            script.identifiers[session] = identifier
            if script.isRemoved {
                self?.remove(script)
            }
        }
    }

    private func remove(_ script: Script) {
        script.isRemoved = true
        for (session, identifier) in script.identifiers {
            send("Page.removeScriptToEvaluateOnNewDocument", ["identifier": identifier], session) { _ in }
        }
        script.identifiers = [:]
    }
}
