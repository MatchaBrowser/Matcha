import MatchaCore
import MatchaMac
import SwiftUI
import WebKit

/// Displays a tab's page view in SwiftUI, in an AppKit container: WebKit's web view, or another engine's view
/// (`EnginePageView`, task 15.3); the settings of WebKit's own view are given only to it.
///
/// The view belongs to the tab: it is never recreated here. To switch tabs or after the tab is reloaded, display
/// another instance with `.id(ObjectIdentifier(pageView))`, so that SwiftUI calls `makeNSView` again instead of reusing
/// the old view. The container takes the web view only at creation and gives it up only if it still holds it: when the
/// page goes to another window (several windows on a Space), the order in which the two windows update doesn't matter.
public struct WebView: NSViewRepresentable {
    public let pageView: NSView
    /// Recipient of the sidebar items dropped on the page (split view); nil: refused.
    public var sidebarDropTarget: (any SidebarItemDropTarget)?
    /// Translation sessions of the window, for the page menu (task 9.3).
    public var translationHost: (any PageTranslationHosting)?
    /// Notes panel of the window, for “Add to Note” in the menu of a selection (task 12.6).
    public var noteQuotes: (any NoteQuoteReceiving)?

    public init(
        pageView: NSView,
        sidebarDropTarget: (any SidebarItemDropTarget)? = nil,
        translationHost: (any PageTranslationHosting)? = nil,
        noteQuotes: (any NoteQuoteReceiving)? = nil,
    ) {
        self.pageView = pageView
        self.sidebarDropTarget = sidebarDropTarget
        self.translationHost = translationHost
        self.noteQuotes = noteQuotes
    }

    public func makeNSView(context _: Context) -> TabWebContainer {
        update(pageView)
        return TabWebContainer(pageView: pageView)
    }

    public func updateNSView(_: TabWebContainer, context _: Context) {
        update(pageView)
    }

    private func update(_ pageView: NSView) {
        guard let webView = pageView as? BrowserWebView else {
            return
        }
        webView.sidebarDropTarget = sidebarDropTarget
        webView.translationHost = translationHost
        webView.noteQuotes = noteQuotes
    }

    public static func dismantleNSView(_ container: TabWebContainer, coordinator _: ()) {
        container.release()
    }
}

/// AppKit parent of a tab's page view in a card.
public final class TabWebContainer: NSView {
    public let pageView: NSView

    public init(pageView: NSView) {
        self.pageView = pageView
        super.init(frame: .zero)
        pageView.frame = bounds
        addSubview(pageView)
    }

    @available(*, unavailable)
    public required init?(coder _: NSCoder) {
        nil
    }

    /// Removes the page view if it is still here (not taken by another window, the peek or a mini window).
    public func release() {
        if pageView.superview === self {
            pageView.removeFromSuperview()
        }
    }

    /// The page view follows the container's size as long as it is in it.
    override public func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        fitWebView()
    }

    override public func layout() {
        super.layout()
        fitWebView()
    }

    private func fitWebView() {
        if pageView.superview === self, pageView.frame != bounds {
            pageView.frame = bounds
        }
    }
}
