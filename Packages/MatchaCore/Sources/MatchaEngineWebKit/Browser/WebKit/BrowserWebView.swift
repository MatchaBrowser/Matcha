import MatchaCore
import MatchaMac
import WebKit

/// Web view of Matcha's tabs.
///
/// What depends on the platform (keyboard, context menu, items dragged from the sidebar, pinch to zoom) is in
/// `AppKit/BrowserWebView+AppKit` and the page menu's files next to it.
public final class BrowserWebView: WKWebView {
    /// Recipient of the sidebar items dropped on this page; nil: refused. `SidebarItemDropTarget` is declared by each
    /// platform, with its own drag events.
    public weak var sidebarDropTarget: (any SidebarItemDropTarget)?
    /// Context menu choice waiting for the window WebKit opens for it, read by `NavigationCoordinator`.
    public var pageMenuIntent = PendingPageMenuIntent()
    /// WebKit's navigation and UI delegate of this page, which hands everything to its events (`attach`).
    public let pageBridge = WebKitPageBridge()
    /// Receives the choices of the page's context menu: its events, when they take them (`attach`).
    public weak var pageMenuDelegate: (any PageMenuDelegate)?
    /// Delegate of a page of the app's own (`AppPageDelegate`), which WebKit only holds weakly.
    public var ownDelegate: AnyObject?
    /// Who receives the messages of the app's scripts in this page: sound, translation, notifications, vault.
    public let scriptRecipients = PageScriptRecipients()
    /// Translation sessions of the window showing this view (task 9.3), for “Translate to …” of the page menu; set
    /// by that window.
    public weak var translationHost: (any PageTranslationHosting)?
    /// Notes panel of the window, for “Add to Note” in the menu of a selection (task 12.6); nil: not offered.
    public weak var noteQuotes: (any NoteQuoteReceiving)?

    /// Inspectable according to the developer tools setting, followed as long as the view exists.
    override public init(frame: CGRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)
        WebInspection.apply(to: self)
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(webInspectionDidChange),
            name: WebInspection.didChange,
            object: nil,
        )
    }

    @available(*, unavailable)
    public required init?(coder _: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    @objc private func webInspectionDidChange() {
        WebInspection.apply(to: self)
    }
}
