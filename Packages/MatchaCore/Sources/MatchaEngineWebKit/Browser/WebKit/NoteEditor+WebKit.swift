import MatchaCore
import MatchaMac
import WebKit

public extension NoteEditor {
    /// An editor whose page is WebKit's, the engine made here (tests).
    convenience init(store: NoteStore, texts: [String: String] = NoteEditorTexts.current, bundle: Bundle = MatchaCoreResources.bundle) {
        self.init(store: store, engine: WebConfigurationFactory(), texts: texts, bundle: bundle)
    }

    /// The editor's web view, for the interface.
    var webView: WKWebView {
        guard let webView = page as? WKWebView else {
            preconditionFailure("A page of another engine")
        }
        return webView
    }
}
