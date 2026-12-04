import AppKit
import CEFBridge
import CoreGraphics
import Foundation
import ImageIO
import MatchaCore

/// The back/forward history of a CEF page as kept by the app: its addresses and the displayed one. CEF can't rebuild a
/// history: a restored page loads the displayed address only, its back list starts again from there.
struct CEFNavigationState: Codable {
    let urls: [URL]
    let index: Int
}

/// Sound, find, capture and PDF of a CEF page (task 15.3), through CEF's own calls and the DevTools protocol.
extension CEFPage {
    // MARK: History to restore

    var navigationState: Data? {
        get {
            var index = -1
            let urls = view.historyURLs(withCurrentIndex: &index).compactMap(URL.init(string:))
            guard urls.indices.contains(index) else {
                return nil
            }
            return try? JSONEncoder().encode(CEFNavigationState(urls: urls, index: index))
        }
        set {
            guard let newValue, let state = try? JSONDecoder().decode(CEFNavigationState.self, from: newValue),
                  state.urls.indices.contains(state.index)
            else {
                return
            }
            loadAddress(state.urls[state.index])
        }
    }

    // MARK: The window's view

    var platformView: AnyObject {
        view
    }

    var peekOpeningPoint: CGPoint {
        PeekLayout.center
    }

    var hostWindow: AnyObject? {
        view.window
    }

    func takePageMenuIntent(for _: PageMenuWindowRequest, at _: Date) -> PageMenuIntent? {
        nil
    }

    var visibleSize: CGSize {
        view.bounds.size
    }

    // MARK: Sound

    /// Paused, then muted for good: the page can't be heard again.
    func suspendAllMedia() {
        evaluate(Self.pauseScript) { _ in }
        view.audioMuted = true
    }

    func pauseAllMedia(then completion: @escaping @MainActor @Sendable () -> Void) {
        evaluate(Self.pauseScript) { _ in completion() }
    }

    func isPlayingMedia(then completion: @escaping @MainActor @Sendable (Bool) -> Void) {
        evaluate(Self.playingScript) { completion($0 as? Bool ?? false) }
    }

    /// Every media element of the document, its frames of the same site included.
    private static let mediaElements = """
    (() => {
        const all = [];
        const collect = (doc) => {
            all.push(...doc.querySelectorAll('video, audio'));
            for (const frame of doc.querySelectorAll('iframe')) {
                try { if (frame.contentDocument) collect(frame.contentDocument); } catch (e) {}
            }
        };
        collect(document);
        return all;
    })()
    """

    private static let pauseScript = "\(mediaElements).forEach((media) => media.pause()); true"
    private static let playingScript = "\(mediaElements).some((media) => !media.paused && !media.ended && media.readyState > 2)"

    /// Runs `expression` in the page and gives its value (JSON values only); nil if it failed.
    private func evaluate(_ expression: String, then completion: @escaping @MainActor (Any?) -> Void) {
        let parameters: [String: Any] = ["expression": expression, "returnByValue": true]
        view.runDevToolsMethod("Runtime.evaluate", parameters: parameters) { result in
            MainActor.assumeIsolated {
                completion((result?["result"] as? [String: Any])?["value"])
            }
        }
    }

    // MARK: Find

    func find(_ text: String, backwards: Bool) async throws -> Bool {
        await withCheckedContinuation { continuation in
            view.findText(text, backwards: backwards) { continuation.resume(returning: $0) }
        }
    }

    func clearFindSelection() {
        view.stopFinding()
    }

    // MARK: Capture and PDF

    func snapshotVisible(then completion: @escaping @MainActor @Sendable (CGImage?) -> Void) {
        view.runDevToolsMethod("Page.captureScreenshot", parameters: ["format": "png"]) { result in
            let image = (result?["data"] as? String)
                .flatMap { Data(base64Encoded: $0) }
                .flatMap { CGImageSourceCreateWithData($0 as CFData, nil) }
                .flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
            MainActor.assumeIsolated { completion(image) }
        }
    }

    /// The whole page in one PDF page, as WebKit makes it: a sheet the size of the content (CSS pixels at 96 per
    /// inch), without margins.
    func pdfData() async throws -> Data {
        let metrics = await devTools("Page.getLayoutMetrics", [:])
        let size = metrics?["cssContentSize"] as? [String: Any]
        let width = (size?["width"] as? Double) ?? visibleSize.width
        let height = (size?["height"] as? Double) ?? visibleSize.height
        let parameters: [String: Any] = [
            "paperWidth": max(width, 1) / 96,
            "paperHeight": max(height, 1) / 96,
            "marginTop": 0, "marginBottom": 0, "marginLeft": 0, "marginRight": 0,
            "printBackground": true,
        ]
        guard let encoded = await devTools("Page.printToPDF", parameters)?["data"] as? String,
              let data = Data(base64Encoded: encoded)
        else {
            throw CocoaError(.fileWriteUnknown)
        }
        return data
    }

    /// A DevTools method's result; it crosses the wait as JSON (a dictionary isn't sendable).
    private func devTools(_ method: String, _ parameters: [String: Any]) async -> [String: Any]? {
        let json: Data? = await withCheckedContinuation { continuation in
            view.runDevToolsMethod(method, parameters: parameters) { result in
                continuation.resume(returning: result.flatMap { try? JSONSerialization.data(withJSONObject: $0) })
            }
        }
        return json.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
    }

    // MARK: Scripts (task 15.5)

    func callScript(_: String, arguments _: [String: Any], in _: PageFrame?, world _: ScriptWorld) async throws -> Any? {
        nil
    }
}
