import AppKit
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import WebKit

/// Gives keyboard focus back to the peek's page view once it has moved into the card: AppKit removes the first
/// responder from a view that changes parent.
@MainActor
enum PeekFocus {
    /// Waits (one second at most) for `pageView` to be in a window under a parent other than `oldHost`, then gives
    /// it keyboard focus if nobody took it in the meantime.
    static func focus(_ pageView: NSView, awayFrom oldHost: NSView?) {
        Task { @MainActor [weak pageView, weak oldHost] in
            for _ in 0 ..< 20 {
                guard let pageView else {
                    return
                }
                if let window = pageView.window, let parent = pageView.superview, parent !== oldHost {
                    if window.firstResponder === window {
                        window.makeFirstResponder(pageView)
                    }
                    return
                }
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }
}
