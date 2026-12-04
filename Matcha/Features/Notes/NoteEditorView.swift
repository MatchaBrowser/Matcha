import MatchaCore
import MatchaMac
import SwiftUI

/// The page of a notes editor (`NoteEditor`) in SwiftUI, whatever its engine. The editor keeps its page: a new view of
/// the same editor shows the same page, without reloading it.
struct NoteEditorView: NSViewRepresentable {
    let editor: NoteEditor

    func makeNSView(context _: Context) -> NSView {
        editor.page.platformView as? NSView ?? NSView()
    }

    func updateNSView(_: NSView, context _: Context) {}
}
