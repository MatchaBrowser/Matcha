import CEFBridge
import Foundation
import MatchaCore

enum CEFScriptError: Error {
    /// The document is gone, or never had this world.
    case frameGone
    /// The function threw.
    case exception(String)
}

/// The app's functions run in a page, and the answers to its scripts' requests.
extension CEFScriptSession {
    /// A document's world, held by the protocol's own reference: it can't mean another document.
    private struct Document {
        let session: String
        let object: String
    }

    func call(_ body: String, arguments: [String: Any], in context: CEFScriptContext?, world: ScriptWorld) async throws -> Any? {
        let names = arguments.keys.sorted()
        let function = CEFScriptBridge.function(CEFScriptBridge.source(recipients: scripts.recipients(in: world)) + body, names: names)
        let values = names.map { arguments[$0] ?? NSNull() }
        let document = if let context {
            try await document(of: context)
        } else {
            try await mainDocument(in: world)
        }
        guard let json = try await call(function, values, on: document) as? String else {
            return nil
        }
        return try JSONSerialization.jsonObject(with: Data(json.utf8), options: .fragmentsAllowed)
    }

    func settle(_ id: Int, value: Any?, refusal: String?, in context: CEFScriptContext) {
        // 0: a message that expects no answer.
        guard id > 0 else {
            return
        }
        var json: String?
        if let value, JSONSerialization.isValidJSONObject([value]) {
            let data = try? JSONSerialization.data(withJSONObject: value, options: .fragmentsAllowed)
            json = data.flatMap { String(data: $0, encoding: .utf8) }
        }
        let arguments: [Any] = [id, json ?? NSNull(), refusal ?? NSNull()]
        Task {
            guard let document = try? await document(of: context) else {
                return
            }
            _ = try? await call("function(id, json, refusal) { this.settle(id, json, refusal); }", arguments, on: document)
        }
    }

    private func document(of context: CEFScriptContext) async throws -> Document {
        let engine = "globalThis.\(CEFScriptBridge.engineName)"
        return try await document(
            "\(engine)?.token === '\(context.token)' ? \(engine) : undefined",
            in: context.identifier,
            session: context.session,
        )
    }

    private func mainDocument(in world: ScriptWorld) async throws -> Document {
        let tree = await view.devTools("Page.getFrameTree")?["frameTree"] as? [String: Any]
        guard let frame = (tree?["frame"] as? [String: Any])?["id"] as? String,
              // The world of this name if the document has it already.
              let created = await view.devTools("Page.createIsolatedWorld", ["frameId": frame, "worldName": world.name]),
              let identifier = created["executionContextId"] as? Int
        else {
            throw CEFScriptError.frameGone
        }
        let recipients = scripts.recipients(in: world)
        if !recipients.isEmpty {
            connect(identifier, of: frame, in: "", world: world)
        }
        return try await document(
            CEFScriptBridge.source(recipients: recipients) + "globalThis.\(CEFScriptBridge.engineName);",
            in: identifier,
            session: "",
        )
    }

    private func document(_ expression: String, in context: Int, session: String) async throws -> Document {
        let answer = await view.devTools("Runtime.evaluate", ["expression": expression, "contextId": context], session: session)
        guard let object = (answer?["result"] as? [String: Any])?["objectId"] as? String else {
            throw CEFScriptError.frameGone
        }
        return Document(session: session, object: object)
    }

    /// Calls `function` on the document's engine object; gives its value (JSON values only).
    private func call(_ function: String, _ arguments: [Any], on document: Document) async throws -> Any? {
        let parameters: [String: Any] = [
            "objectId": document.object,
            "functionDeclaration": function,
            "arguments": arguments.map { ["value": $0] },
            "awaitPromise": true,
            "returnByValue": true,
        ]
        let answer = await view.devTools("Runtime.callFunctionOn", parameters, session: document.session)
        send("Runtime.releaseObject", ["objectId": document.object], in: document.session)
        guard let answer else {
            throw CEFScriptError.frameGone
        }
        if let details = answer["exceptionDetails"] as? [String: Any] {
            let exception = details["exception"] as? [String: Any]
            throw CEFScriptError.exception(exception?["description"] as? String ?? details["text"] as? String ?? "")
        }
        return (answer["result"] as? [String: Any])?["value"]
    }
}

extension MCEFBrowserView {
    /// A DevTools method's result; it crosses the wait as JSON (a dictionary isn't sendable).
    func devTools(_ method: String, _ parameters: [String: Any] = [:], session: String = "") async -> [String: Any]? {
        let json: Data? = await withCheckedContinuation { continuation in
            runDevToolsMethod(method, parameters: parameters, session: session) { result in
                continuation.resume(returning: result.flatMap { try? JSONSerialization.data(withJSONObject: $0) })
            }
        }
        return json.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
    }
}
