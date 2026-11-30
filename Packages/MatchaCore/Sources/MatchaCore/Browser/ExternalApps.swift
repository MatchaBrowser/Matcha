import CoreGraphics
import Foundation

/// An app that handles a kind of link (`mailto:`, `zoommtg:`…), as the page's banner names it.
public struct ExternalApp {
    /// Its name (“Zoom”); nil if the system does not give it.
    public let name: String?
    /// Its icon; nil: the banner shows the action's symbol.
    public let icon: CGImage?

    public init(
        name: String? = nil,
        icon: CGImage? = nil,
    ) {
        self.name = name
        self.icon = icon
    }
}

/// Links to other apps (audit W2): the system's (`ExternalApps.system`, one per platform: `ExternalApps+AppKit`, given
/// by the app through `SessionServices`), replaced in tests.
@MainActor
public struct ExternalApps {
    /// Hands `url` to the app that handles it; false if none does.
    public var open: (URL) -> Bool
    /// App that handles `url`; nil if none does.
    public var handler: (URL) -> ExternalApp?

    public init(
        open: @escaping (URL) -> Bool,
        handler: @escaping (URL) -> ExternalApp?,
    ) {
        self.open = open
        self.handler = handler
    }

    /// No other app: links to other apps go nowhere (sessions made without a platform).
    public static let none = ExternalApps(open: { _ in false }, handler: { _ in nil })
}
