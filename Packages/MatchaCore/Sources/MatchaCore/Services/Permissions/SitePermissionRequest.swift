import Foundation
import Observation
import OSLog

/// Permission request waiting for the user's answer in the banner of the page that made it.
public struct SitePermissionRequest: Identifiable {
    public let id = UUID()
    /// Origin of the main page; nil if it cannot be remembered (page without a host: local file…).
    public let origin: SiteOrigin?
    /// Website of the requesting frame, if it is not the page's (embedded frame).
    public let frameName: String?
    /// Permissions requested by the page.
    public let requested: Set<SitePermissionKind>
    /// Those that the banner asks for: without a remembered decision.
    public let asked: Set<SitePermissionKind>
    /// Where to remember the answer; nil: nowhere.
    public let scope: SitePermissionScope?
    public let response: PermissionResponse

    public init(
        origin: SiteOrigin? = nil,
        frameName: String? = nil,
        requested: Set<SitePermissionKind>,
        asked: Set<SitePermissionKind>,
        scope: SitePermissionScope? = nil,
        response: PermissionResponse,
    ) {
        self.origin = origin
        self.frameName = frameName
        self.requested = requested
        self.asked = asked
        self.scope = scope
        self.response = response
    }

    /// “Always Allow” is offered only if the decision can be remembered.
    public var canRemember: Bool {
        origin != nil && scope != nil
    }
}
