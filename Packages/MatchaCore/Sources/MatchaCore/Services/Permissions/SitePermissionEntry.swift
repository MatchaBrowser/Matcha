import Foundation

/// Remembered decision of a profile for an origin and a permission.
public nonisolated struct SitePermissionEntry: Hashable, Identifiable, Sendable {
    public struct Key: Hashable, Sendable {
        public let profileID: UUID?
        public let origin: SiteOrigin
        public let kind: SitePermissionKind

        public init(
            profileID: UUID? = nil,
            origin: SiteOrigin,
            kind: SitePermissionKind,
        ) {
            self.profileID = profileID
            self.origin = origin
            self.kind = kind
        }
    }

    public let key: Key
    public var decision: SitePermissionDecision
    public var date: Date

    public init(
        key: Key,
        decision: SitePermissionDecision,
        date: Date,
    ) {
        self.key = key
        self.decision = decision
        self.date = date
    }

    public var id: Key {
        key
    }

    public var profileID: UUID? {
        key.profileID
    }

    public var origin: SiteOrigin {
        key.origin
    }

    public var kind: SitePermissionKind {
        key.kind
    }
}
