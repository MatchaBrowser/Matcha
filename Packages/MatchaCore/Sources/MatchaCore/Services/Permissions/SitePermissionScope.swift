import Foundation
import Observation
import OSLog
import SwiftData

/// Decisions seen by the pages of a profile: those of a Space, of its Peek or of a mini window.
public struct SitePermissionScope {
    public let store: SitePermissionStore
    public let profileID: UUID?

    public init(
        store: SitePermissionStore,
        profileID: UUID? = nil,
    ) {
        self.store = store
        self.profileID = profileID
    }

    public func decisions(for origin: SiteOrigin) -> [SitePermissionKind: SitePermissionDecision] {
        store.decisions(for: origin, profileID: profileID)
    }

    public func decision(_ kind: SitePermissionKind, for origin: SiteOrigin) -> SitePermissionDecision? {
        store.decision(kind, for: origin, profileID: profileID)
    }

    public func set(_ decision: SitePermissionDecision?, for kind: SitePermissionKind, origin: SiteOrigin) {
        store.set(decision, for: kind, origin: origin, profileID: profileID)
    }

    public func isAllowed(_ action: SiteAction, origin: SiteOrigin) -> Bool {
        store.actions.isAllowed(action, origin: origin, profileID: profileID)
    }

    public func allow(_ action: SiteAction, origin: SiteOrigin) {
        store.actions.allow(action, origin: origin, profileID: profileID)
    }

    /// Actions allowed for `origin`, in the site settings.
    public func actions(for origin: SiteOrigin) -> [SiteActionAllowances.Entry] {
        store.actions.actions(for: origin, profileID: profileID)
    }
}
