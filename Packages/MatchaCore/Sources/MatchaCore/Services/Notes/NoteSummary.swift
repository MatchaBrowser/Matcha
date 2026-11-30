import Foundation

/// A note as the interface lists it, without its document (task 12.1): read from a `NoteRecord`.
public nonisolated struct NoteSummary: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var profileID: UUID?
    /// Folder of the library; nil at its root.
    public var folderID: UUID?
    /// Linked page; nil for a standalone note.
    public var link: NoteLink?
    public var createdAt: Date
    public var modifiedAt: Date
    /// Size of the document in UTF-8 bytes.
    public var contentSize = 2

    public init(
        id: UUID,
        title: String,
        profileID: UUID? = nil,
        folderID: UUID? = nil,
        link: NoteLink? = nil,
        createdAt: Date,
        modifiedAt: Date,
        contentSize: Int = 2,
    ) {
        self.id = id
        self.title = title
        self.profileID = profileID
        self.folderID = folderID
        self.link = link
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.contentSize = contentSize
    }

    /// Too large to go to the other Macs (`SYNC.md` § 2.10): it stays on this one.
    public var isTooLargeToSync: Bool {
        contentSize > NoteSyncLimit.warningContentBytes
    }
}

/// A folder of the notes library (task 12.1): read from a `NoteFolderRecord`.
public nonisolated struct NoteFolder: Identifiable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var order: Int
    public var profileID: UUID?
    /// Parent folder; nil at the root of the library.
    public var parentID: UUID?

    public init(
        id: UUID,
        name: String,
        order: Int,
        profileID: UUID? = nil,
        parentID: UUID? = nil,
    ) {
        self.id = id
        self.name = name
        self.order = order
        self.profileID = profileID
        self.parentID = parentID
    }
}

/// What became of a document given to the store.
public nonisolated enum NoteSaveResult: Equatable, Sendable {
    case saved
    /// Same document as the saved one: nothing written.
    case unchanged
    /// Larger than `NoteStore.maximumContentBytes`: not saved, the editor keeps it and says so.
    case tooLarge
    /// No such note (deleted meanwhile), or no store (private window).
    case notFound
}
