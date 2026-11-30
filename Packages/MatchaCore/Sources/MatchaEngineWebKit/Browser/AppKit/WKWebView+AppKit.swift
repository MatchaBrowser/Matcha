import AppKit
import MatchaCore
import MatchaMac
import WebKit

/// Window of a view on this platform (`PopupOpener`).
public typealias PlatformWindow = NSWindow

public extension WKWebView {
    /// Gives the keyboard back to the page, after a native list over it (`VaultFieldSuggestions`).
    func focusPage() {
        window?.makeFirstResponder(self)
    }

    /// `takeSnapshot`, whose image is an `NSImage` on the Mac (a `UIImage` on iOS): `completion` gets its bitmap, or
    /// nil.
    func takeSnapshotImage(with configuration: WKSnapshotConfiguration, completion: @escaping @MainActor (CGImage?) -> Void) {
        takeSnapshot(with: configuration) { image, _ in
            completion(image?.cgImage(forProposedRect: nil, context: nil, hints: nil))
        }
    }
}
