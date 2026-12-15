import CEFBridge
import Foundation
import MatchaCore

/// The app's scripts in the page (task 15.5).
extension CEFPage {
    /// Runs in the frame a message came from, in that message's world; a frame given otherwise has no world of the app.
    func callScript(_ body: String, arguments: [String: Any], in frame: PageFrame?, world: ScriptWorld) async throws -> Any? {
        var context: CEFScriptContext?
        if let frame {
            guard let known = (frame.handle as? CEFFrameHandle)?.context, known.world == world else {
                throw PageScriptError.foreignFrame
            }
            context = known
        }
        return try await scriptSession.call(body, arguments: arguments, in: context, world: world)
    }

    nonisolated func browserDidStart() {
        MainActor.assumeIsolated {
            scriptSession.start { [weak self] in
                Task {
                    if self?.appPage == nil {
                        await CEFPageConfiguration.beforeFirstLoad?()
                    }
                    self?.view.startLoading()
                }
            }
        }
    }

    nonisolated func browserDevToolsEvent(_ method: String, parameters: Data, session: String) {
        MainActor.assumeIsolated {
            guard let fields = try? JSONSerialization.jsonObject(with: parameters) as? [String: Any] else {
                return
            }
            scriptSession.receive(method, parameters: fields, session: session, from: self)
        }
    }
}
