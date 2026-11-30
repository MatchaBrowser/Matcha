import Foundation
import OSLog

/// Find in the tab's page (task 5.3), through the engine's find (`BrowserPage.find`): it only tells whether a match exists,
/// not how many; the match found becomes the page's selection, and the page scrolls to it.
extension BrowserTab: FindPerformer {
    /// Deselects, in a separate JavaScript world that the page cannot modify. Main frame only: a match found in an
    /// embedded frame stays selected.
    public static let deselectScript = "window.getSelection().removeAllRanges(); true"

    public func search(_ query: String, direction: FindDirection) async -> Bool? {
        guard let webPage else {
            return nil
        }
        do {
            return try await webPage.find(query, backwards: direction == .backward)
        } catch {
            // Never the searched text.
            Logger.browser.error("Find in page failed: \(String(describing: type(of: error)), privacy: .public)")
            return nil
        }
    }

    public func deselectMatch() {
        webPage?.clearFindSelection()
    }
}
