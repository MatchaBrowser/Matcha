import Foundation

/// History as seen by the pages of a Space (tabs and Peek) or of a mini window (without a Space): where and for
/// which profile to keep their visits. Absent for a private window.
public struct HistoryScope {
    public let store: HistoryStore
    public let profileID: UUID?
    public let spaceID: UUID?

    public init(
        store: HistoryStore,
        profileID: UUID? = nil,
        spaceID: UUID? = nil,
    ) {
        self.store = store
        self.profileID = profileID
        self.spaceID = spaceID
    }
}
