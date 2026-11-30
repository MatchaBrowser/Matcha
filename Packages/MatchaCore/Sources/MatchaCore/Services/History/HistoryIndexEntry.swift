import Foundation

/// An address in a profile's history, with all visits of the same key grouped together.
public nonisolated struct HistoryIndexEntry: Equatable, Sendable {
    public let urlKey: String
    /// Address of the most recent visit.
    public let url: URL
    /// Title of the most recent visit that has one.
    public let title: String?
    public let visitCount: Int
    public let lastVisit: Date
    /// Folded title and address, compared with the command bar's text and the window's search.
    public let fields: CommandMatchFields
    public let characters: HistoryCharacterMask

    /// `previous`: the replaced entry, whose folded fields are reused if the address and title have not changed.
    public init(urlKey: String, url: URL, title: String?, visitCount: Int, lastVisit: Date, previous: Self? = nil) {
        self.urlKey = urlKey
        self.url = url
        self.title = title
        self.visitCount = visitCount
        self.lastVisit = lastVisit
        if let previous, previous.url == url, previous.title == title {
            fields = previous.fields
            characters = previous.characters
        } else {
            // The title the command bar shows and compares (`HistoryProvider`): the readable address otherwise.
            fields = CommandMatchFields(titles: [title ?? CommandText.displayURL(url)], url: url)
            characters = HistoryCharacterMask(fields.titles + [fields.address].compactMap(\.self))
        }
    }

    /// What the command bar receives.
    public var historyEntry: HistoryEntry {
        HistoryEntry(url: url, title: title, visitCount: visitCount, lastVisit: lastVisit)
    }
}
