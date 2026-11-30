import Foundation

/// What is saved of a tab (apart from its place in the sidebar, described by `SidebarPosition`).
public nonisolated struct StoredTab: Hashable, Sendable {
    public var id: UUID
    public var url: URL?
    public var title: String?
    public var pinnedURL: URL?
    public var pinnedTitle: String?
    /// Name given by the user (`BrowserTab.customTitle`).
    public var customTitle: String?
    public var lastActivity: Date
    /// WebKit navigation state (back/forward history, scrolling), opaque.
    public var interactionState: Data?
    /// What its local file may read (`BrowserTab.fileReadAccess`, review WB11).
    public var fileReadAccess: URL?

    public init(
        id: UUID,
        url: URL? = nil,
        title: String? = nil,
        pinnedURL: URL? = nil,
        pinnedTitle: String? = nil,
        customTitle: String? = nil,
        lastActivity: Date,
        interactionState: Data? = nil,
        fileReadAccess: URL? = nil,
    ) {
        self.id = id
        self.url = url
        self.title = title
        self.pinnedURL = pinnedURL
        self.pinnedTitle = pinnedTitle
        self.customTitle = customTitle
        self.lastActivity = lastActivity
        self.interactionState = interactionState
        self.fileReadAccess = fileReadAccess
    }
}

public nonisolated extension StoredTab {
    /// Schemes a restored tab loads again (review WB12): websites and local files, plus `about:blank` and the schemes
    /// the app or the engine serves to the tab's pages (`servedSchemes`: the source viewer, extension pages).
    static let restorableSchemes: Set<String> = ["http", "https", "file"]

    /// `url` if a restored tab may load it again; nil for any other address (`data:`, `blob:`, `javascript:`, another
    /// app's scheme): whatever saved it (an older version, a damaged database), a relaunch never runs it.
    static func restorable(_ url: URL?, servedSchemes: Set<String> = []) -> URL? {
        guard let url, let scheme = url.scheme?.lowercased() else {
            return nil
        }
        // `about:blank`, with a fragment that WebKit may give encoded (`about:blank%23b`).
        let isBlank = url.absoluteString.lowercased().hasPrefix("about:blank")
        // A note in a tab (task 12.5): never loaded by a web view.
        let isNote = NoteTab.noteID(in: url) != nil
        return restorableSchemes.contains(scheme) || servedSchemes.contains(scheme) || isBlank || isNote ? url : nil
    }
}
