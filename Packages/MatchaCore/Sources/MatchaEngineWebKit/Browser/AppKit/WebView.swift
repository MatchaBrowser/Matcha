import MatchaCore
import MatchaMac
import SwiftUI
import WebKit

/// Displays a tab's web view in SwiftUI, in an AppKit container.
///
/// The view belongs to the tab: it is never recreated here. To switch tabs or after the tab is reloaded, display
/// another instance with `.id(ObjectIdentifier(webView))`, so that SwiftUI calls `makeNSView` again instead of reusing
/// the old view. The container takes the web view only at creation and gives it up only if it still holds it: when the
/// page goes to another window (several windows on a Space), the order in which the two windows update doesn't matter.
public struct WebView: NSViewRepresentable {
    public let webView: WKWebView
    /// Recipient of the sidebar items dropped on the page (split view); nil: refused.
    public var sidebarDropTarget: (any SidebarItemDropTarget)?
    /// Translation sessions of the window, for the page menu (task 9.3).
    public var translationHost: (any PageTranslationHosting)?
    /// Notes panel of the window, for “Add to Note” in the menu of a selection (task 12.6).
    public var noteQuotes: (any NoteQuoteReceiving)?

    public init(
        webView: WKWebView,
        sidebarDropTarget: (any SidebarItemDropTarget)? = nil,
        translationHost: (any PageTranslationHosting)? = nil,
        noteQuotes: (any NoteQuoteReceiving)? = nil,
    ) {
        self.webView = webView
        self.sidebarDropTarget = sidebarDropTarget
        self.translationHost = translationHost
        self.noteQuotes = noteQuotes
    }

    public func makeNSView(context _: Context) -> TabWebContainer {
        update(webView)
        return TabWebContainer(webView: webView)
    }

    public func updateNSView(_: TabWebContainer, context _: Context) {
        update(webView)
    }

    private func update(_ webView: WKWebView) {
        (webView as? BrowserWebView)?.sidebarDropTarget = sidebarDropTarget
        (webView as? BrowserWebView)?.translationHost = translationHost
        (webView as? BrowserWebView)?.noteQuotes = noteQuotes
    }

    public static func dismantleNSView(_ container: TabWebContainer, coordinator _: ()) {
        container.release()
    }
}

/// AppKit parent of a tab's web view in a card.
public final class TabWebContainer: NSView {
    public let webView: WKWebView

    public init(webView: WKWebView) {
        self.webView = webView
        super.init(frame: .zero)
        webView.frame = bounds
        addSubview(webView)
    }

    @available(*, unavailable)
    public required init?(coder _: NSCoder) {
        nil
    }

    /// Removes the web view if it is still here (not taken by another window, the peek or a mini window).
    public func release() {
        if webView.superview === self {
            webView.removeFromSuperview()
        }
    }

    /// The web view follows the container's size as long as it is in it.
    override public func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        fitWebView()
    }

    override public func layout() {
        super.layout()
        fitWebView()
    }

    private func fitWebView() {
        if webView.superview === self, webView.frame != bounds {
            webView.frame = bounds
        }
    }
}
