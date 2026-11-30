import CoreGraphics
import Foundation

/// What tab sleeping asks the page (task 5.6), replaceable in the tests: the sound, and the page snapshot. Both are
/// asynchronous; without an answer in time, the page is considered busy (no sleep) or without a snapshot.
@MainActor
public struct TabLifecycleProbes {
    /// The engine's answer deadline: a page that does not answer may be playing sound.
    public static let timeout = Duration.seconds(2)

    /// True if the page is playing media, or if the engine did not answer in time.
    public var isPlayingMedia: @MainActor (any BrowserPage) async -> Bool
    /// Snapshot of the page displayed (its address is given separately), or nil.
    public var snapshot: @MainActor (any BrowserPage, URL?) async -> TabSnapshot?

    public init(
        isPlayingMedia: @escaping @MainActor (any BrowserPage) async -> Bool,
        snapshot: @escaping @MainActor (any BrowserPage, URL?) async -> TabSnapshot?,
    ) {
        self.isPlayingMedia = isPlayingMedia
        self.snapshot = snapshot
    }

    public static let engine = TabLifecycleProbes(isPlayingMedia: isPlayingMedia(in:), snapshot: snapshot(of:url:))

    /// Only “playing” counts (a paused video can be unloaded). Conservative: as checked (task 5.10), WebKit answers
    /// “playing” as soon as a media element of the page is not paused, even loaded but never started, or muted (Web
    /// Audio and `new Audio()` included), and “paused” when none plays but one is paused.
    public static func isPlayingMedia(in page: any BrowserPage) async -> Bool {
        await CallbackTimeout.value(timeout: timeout, fallback: true) { done in
            page.isPlayingMedia { done($0) }
        }
    }

    /// The visible part of the page, without waiting for a screen update: the page of a hidden tab is in no window (the
    /// engine draws it anyway). Nothing for a page without a size (tab opened in the background, never displayed).
    public static func snapshot(of page: any BrowserPage, url: URL?) async -> TabSnapshot? {
        let size = page.visibleSize
        guard size.width >= 1, size.height >= 1 else {
            return nil
        }
        let image = await CallbackTimeout.value(timeout: timeout, fallback: nil as CGImage?) { done in
            page.snapshotVisible { done($0) }
        }
        // Scaling and JPEG encoding off the main thread (audit H4).
        guard let image, let data = await TabSnapshot.encode(image) else {
            return nil
        }
        return TabSnapshot(data: data, url: url, pageWidth: size.width)
    }
}
