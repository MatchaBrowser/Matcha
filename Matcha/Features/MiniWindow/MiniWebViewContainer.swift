import AppKit
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import SwiftUI
import WebKit

/// AppKit view that holds a mini window's page view. It alone adds and removes it: SwiftUI never manipulates the
/// page view, which can thus move into a Space without reloading (“Open in Space”): it is removed here before the
/// main window's card displays it, and never has two parents. The sign-in windows (task 5.8) use it too.
final class MiniWebViewContainer: NSView {
    private(set) weak var pageView: NSView?

    /// Shows `pageView`, at the container's size.
    func attach(_ pageView: NSView) {
        guard pageView.superview !== self else {
            return
        }
        self.pageView?.removeFromSuperview()
        pageView.removeFromSuperview()
        pageView.frame = bounds
        addSubview(pageView)
        self.pageView = pageView
    }

    /// Removes the page view (handed to a Space, closing).
    func detach() {
        guard let pageView else {
            return
        }
        if pageView.superview === self {
            pageView.removeFromSuperview()
        }
        self.pageView = nil
    }

    /// The page view follows the container's size while it is inside it, without touching its `autoresizingMask`,
    /// which the card manages once it has received it (same rule as Peek, task 4.4).
    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        fitWebView()
    }

    override func layout() {
        super.layout()
        fitWebView()
    }

    private func fitWebView() {
        if let pageView, pageView.superview === self, pageView.frame != bounds {
            pageView.frame = bounds
        }
    }
}

/// The container in SwiftUI: always the same one, never recreated.
struct MiniWebViewContainerView: NSViewRepresentable {
    let container: MiniWebViewContainer

    func makeNSView(context _: Context) -> MiniWebViewContainer {
        container
    }

    func updateNSView(_: MiniWebViewContainer, context _: Context) {}
}
