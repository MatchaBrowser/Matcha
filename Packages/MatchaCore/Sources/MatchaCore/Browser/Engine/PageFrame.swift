import Foundation

/// A frame of a page, as the engine reports it with a message of the app's scripts (and, from task 14.4, with what a page
/// asks: permission, dialog, download, window). Rule WB1, required of every engine: a decision about a page is made on
/// the frame that asks for it, its origin and whether it is the main frame, never on the tab's address.
public struct PageFrame {
    public let isMainFrame: Bool
    /// Security origin of the frame's document, as the engine gives it (never deduced from the tab's address).
    public let origin: FrameOrigin
    /// Address of the frame's document as the engine knows it; nil if unknown.
    public let url: URL?
    /// The engine's own handle on the frame, to run a script in it (`PageScriptRunning.callScript`); only the engine
    /// that made it reads it.
    public let handle: AnyObject

    public init(
        isMainFrame: Bool,
        origin: FrameOrigin,
        url: URL? = nil,
        handle: AnyObject,
    ) {
        self.isMainFrame = isMainFrame
        self.origin = origin
        self.url = url
        self.handle = handle
    }
}

/// Security origin of a frame: scheme, host and port as the engine gives them. An opaque origin (sandboxed frame,
/// `data:`) has an empty host.
public nonisolated struct FrameOrigin: Hashable, Sendable {
    public let scheme: String
    public let host: String
    /// 0 when the engine gives none (the scheme's default port).
    public let port: Int

    public init(
        scheme: String,
        host: String,
        port: Int,
    ) {
        self.scheme = scheme
        self.host = host
        self.port = port
    }

    /// The origin as a permissions key; nil without a host (local file, opaque origin).
    public var siteOrigin: SiteOrigin? {
        SiteOrigin(scheme: scheme, host: host, port: port)
    }
}
