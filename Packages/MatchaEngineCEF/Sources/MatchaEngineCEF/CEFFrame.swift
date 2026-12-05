import CEFBridge
import Foundation
import MatchaCore

/// CEF's handle on a frame (`PageFrame.handle`): the world its message came from, where the app can run functions; or
/// only its identifier, for a frame reported by CEF itself.
final class CEFFrameHandle {
    let identifier: String
    let context: CEFScriptContext?

    init(identifier: String) {
        self.identifier = identifier
        context = nil
    }

    init(context: CEFScriptContext) {
        identifier = ""
        self.context = context
    }
}

extension PageFrame {
    /// The frame CEF reports; its origin is that of its document's address (CEF gives no other).
    init(_ frame: MCEFFrameInfo) {
        let url = frame.url.flatMap(URL.init(string:))
        self.init(
            isMainFrame: frame.isMainFrame,
            origin: FrameOrigin(url: url),
            url: url,
            handle: CEFFrameHandle(identifier: frame.identifier),
        )
    }
}

extension FrameOrigin {
    /// The origin of `url`: an empty host for an address without one (`data:`, `about:`, a local file).
    init(url: URL?) {
        self.init(scheme: url?.scheme ?? "", host: url?.host() ?? "", port: url?.port ?? 0)
    }
}
