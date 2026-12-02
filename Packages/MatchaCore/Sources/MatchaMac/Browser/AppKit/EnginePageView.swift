import AppKit
import MatchaCore

/// A page's own view on the Mac, whatever its engine (WebKit's web view, CEF's browser view): the interface shows it,
/// gives it the keyboard and finds it under a click without naming the engine (task 15.3).
public protocol EnginePageView: NSView {}

public extension NSView {
    /// The page view holding this view (itself included); nil outside of a page.
    var enclosingPageView: NSView? {
        sequence(first: self, next: \.superview).first { $0 is any EnginePageView }
    }
}

public extension BrowserTab {
    /// The view of the tab's page; nil when it is unloaded.
    var pageView: NSView? {
        webPage?.platformView as? NSView
    }

    /// The view of the tab's page, created if needed (`makePageIfNeeded`).
    @discardableResult
    func makePageViewIfNeeded() -> NSView? {
        makePageIfNeeded().platformView as? NSView
    }
}
