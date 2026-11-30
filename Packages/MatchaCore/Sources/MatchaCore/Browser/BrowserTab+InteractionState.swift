import Foundation
import OSLog

public extension BrowserTab {
    /// Keeps the page's navigation state, to restore it later; false if it could not be read.
    @discardableResult
    func captureInteractionState() -> Bool {
        guard let webPage else {
            return false
        }
        guard let state = webPage.navigationState else {
            Logger.browser.notice("Unreadable navigation state: the tab will be restored from its address")
            return false
        }
        savedInteractionState = state
        return true
    }
}
