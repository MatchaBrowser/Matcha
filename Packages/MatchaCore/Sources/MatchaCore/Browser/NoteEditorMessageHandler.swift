import OSLog

/// What the notes editor's page sends (`NoteEditorScript`, read from its world and its main frame only) and asks
/// (links, the end of its process). Holds the editor weakly: the engine holds this object.
public final class NoteEditorMessageHandler: PageScriptMessageHandler, AppPageEvents {
    public weak var editor: NoteEditor?

    public func receive(_ message: PageScriptMessage) {
        guard message.frame.isMainFrame, let parsed = NoteEditorMessage(body: message.body) else {
            Logger.notes.notice("Malformed note editor message: refused")
            return
        }
        editor?.receive(parsed)
    }

    /// A link of the note (http or https) goes to the browser; any other address is refused.
    public func appPage(wantsToOpen url: URL) {
        guard SiteOrigin.web(of: url) != nil else {
            return
        }
        editor?.openLink?(url)
    }

    public func appPageProcessDidTerminate() {
        editor?.pageDidTerminate()
    }
}
