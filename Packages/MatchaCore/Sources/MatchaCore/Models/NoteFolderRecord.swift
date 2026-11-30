import Foundation
import SwiftData

/// Saved folder of the notes library (task 12.1). Deleting it deletes its notes and its subfolders. “Page Notes” is not
/// one: it shows the linked notes, whatever their folder.
@Model
public final class NoteFolderRecord {
    public var id = UUID()
    public var name = ""
    /// Rank among the folders of the same parent.
    public var order = 0
    /// Profile the folder belongs to, like its notes.
    public var profileID: UUID?
    /// Parent folder; nil at the root of the library.
    public var parent: NoteFolderRecord?
    @Relationship(deleteRule: .cascade, inverse: \NoteFolderRecord.parent) public var children: [NoteFolderRecord]? = []
    @Relationship(deleteRule: .cascade, inverse: \NoteRecord.folder) public var notes: [NoteRecord]? = []

    public init(id: UUID = UUID(), name: String, order: Int = 0, profileID: UUID?) {
        self.id = id
        self.name = name
        self.order = order
        self.profileID = profileID
    }
}
