import Foundation
import SwiftData

/// A profile's remembered decision for a website and a permission (task 5.2): “Always Allow” or “Don't Allow” in
/// the banner, or the choice made in the site settings. “Allow Once” is never saved, nor is a private window
/// (its decisions stay in memory, `SitePermissionStore`). Stays on the Mac (`SYNC.md`).
@Model
public final class SitePermissionRecord {
    public var id = UUID()
    /// Profile whose pages are concerned.
    public var profileID: UUID?
    /// Origin of the main page (`SiteOrigin.key`): “https://meet.google.com”, “http://localhost:8080”.
    public var originKey = ""
    /// Permission, as text (`SitePermissionKind`): `camera`, `microphone`.
    public var kindValue = ""
    /// Decision, as text (`SitePermissionDecision`): `allow`, `deny`.
    public var decisionValue = ""
    public var date = Date.now

    public init(profileID: UUID?, originKey: String, kind: SitePermissionKind, decision: SitePermissionDecision, date: Date = .now) {
        self.profileID = profileID
        self.originKey = originKey
        kindValue = kind.rawValue
        decisionValue = decision.rawValue
        self.date = date
    }
}
