import Foundation
import SwiftData

/// Saved profile: its Spaces share cookies and website data, and its favorites.
@Model
public final class ProfileRecord {
    public var id = UUID()
    public var name = ""
    public var order = 0
    @Relationship(deleteRule: .cascade, inverse: \SpaceRecord.profile) public var spaces: [SpaceRecord]? = []
    /// The profile's favorites, shared by all its Spaces.
    @Relationship(deleteRule: .cascade, inverse: \TabRecord.profile) public var favorites: [TabRecord]? = []

    public init(id: UUID = UUID(), name: String, order: Int = 0) {
        self.id = id
        self.name = name
        self.order = order
    }
}
