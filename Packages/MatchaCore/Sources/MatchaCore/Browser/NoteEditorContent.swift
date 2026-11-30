import Foundation

/// The notes editor's page and files (`NoteEditorResources`), read from `bundle`, as the engine serves them.
public nonisolated struct NoteEditorContent: AppPageContent {
    public let bundle: Bundle

    public init(
        bundle: Bundle,
    ) {
        self.bundle = bundle
    }

    public var scheme: String {
        NoteEditorResources.scheme
    }

    public var pageAddress: URL {
        URL(string: NoteEditorResources.pageAddress) ?? URL(fileURLWithPath: "/")
    }

    public func isPage(_ url: URL) -> Bool {
        NoteEditorResources.isPage(url)
    }

    public func resource(for url: URL) -> AppPageResource? {
        guard let file = NoteEditorResources.file(for: url), let data = NoteEditorResources.data(of: file, in: bundle) else {
            return nil
        }
        return AppPageResource(data: data, headers: NoteEditorResources.headers(for: file))
    }
}
