import MatchaCore
import MatchaMac
import WebKit

public extension FrameOrigin {
    init(_ origin: WKSecurityOrigin) {
        self.init(scheme: origin.protocol, host: origin.host, port: origin.port)
    }
}

public extension PageFrame {
    /// The frame WebKit names; its `WKFrameInfo` is the handle that runs a script in it.
    init(_ info: WKFrameInfo) {
        self.init(isMainFrame: info.isMainFrame, origin: FrameOrigin(info.securityOrigin), url: info.request.url, handle: info)
    }
}
