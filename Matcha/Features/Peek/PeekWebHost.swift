import AppKit
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import SwiftUI
import WebKit

/// Shows the peek's page view in an AppKit container. The container, parent of the page view in the responder
/// chain, receives `cancelOperation:` when the page has not kept ⎋ (or ⌘.): the peek closes. The page view is only
/// added at creation: when it leaves for the card (“Open as Tab”), the container never takes it back.
struct PeekWebHost: NSViewRepresentable {
    let pageView: NSView
    /// Translation sessions of the window, for the page menu (task 9.3).
    let translationHost: (any PageTranslationHosting)?
    let onCancel: () -> Void

    func makeNSView(context _: Context) -> PeekWebContainer {
        (pageView as? BrowserWebView)?.translationHost = translationHost
        let container = PeekWebContainer(pageView: pageView)
        container.onCancel = onCancel
        return container
    }

    func updateNSView(_ container: PeekWebContainer, context _: Context) {
        (pageView as? BrowserWebView)?.translationHost = translationHost
        container.onCancel = onCancel
    }
}

/// AppKit parent of the peek's page view.
final class PeekWebContainer: NSView {
    let pageView: NSView
    var onCancel: (() -> Void)?
    /// The page takes keyboard focus only once, at the first appearance.
    private var wantsFocus = true

    init(pageView: NSView) {
        self.pageView = pageView
        super.init(frame: .zero)
        addSubview(pageView)
        pageView.frame = bounds
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        nil
    }

    /// The page view follows the container's size as long as it is in it (without touching its `autoresizingMask`,
    /// which the card manages once it has received it).
    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        if pageView.superview === self {
            pageView.frame = bounds
        }
    }

    /// On appearance, the peek's page takes keyboard focus from the originating page (or from nobody), never from
    /// a field.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard wantsFocus, let window, pageView.superview === self else {
            return
        }
        wantsFocus = false
        if window.firstResponder === window || (window.firstResponder as? NSView)?.enclosingPageView != nil {
            window.makeFirstResponder(pageView)
        }
    }

    /// ⎋ or ⌘. that the page did not keep.
    override func cancelOperation(_: Any?) {
        onCancel?()
    }
}
