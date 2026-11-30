import CoreGraphics
import Foundation

/// A website's request waiting in its page's banner until the user answers (audits W2 and W7).
public struct SiteActionRequest: Identifiable {
    public let id = UUID()
    public let action: SiteAction
    /// Origin of the page; nil if the answer can't be remembered (page without a website: local file).
    public let origin: SiteOrigin?
    /// Where to remember “Always”; nil: nowhere.
    public let scope: SitePermissionScope?
    /// For a link to another app: its name (“Zoom”) and icon.
    public var appName: String?
    public var appIcon: CGImage?
    /// Does what the website asked.
    public let perform: @MainActor () -> Void
    /// The user said no, or the page went away without an answer.
    public var decline: @MainActor () -> Void = {}

    public init(
        action: SiteAction,
        origin: SiteOrigin? = nil,
        scope: SitePermissionScope? = nil,
        appName: String? = nil,
        appIcon: CGImage? = nil,
        perform: @escaping @MainActor () -> Void,
        decline: @escaping @MainActor () -> Void = {},
    ) {
        self.action = action
        self.origin = origin
        self.scope = scope
        self.appName = appName
        self.appIcon = appIcon
        self.perform = perform
        self.decline = decline
    }

    /// “Always” is offered only if the answer can be remembered.
    public var canRemember: Bool {
        origin != nil && scope != nil
    }
}
