import Foundation
import MatchaCore

/// What the CEF pages of a tab are made from: their profile and the app's scripts (installed by task 15.5).
@MainActor
final class CEFPageConfiguration: BrowserPageConfiguration {
    let profile: any BrowserProfile
    let scripts = CEFPageScripts()
    /// Set while a page of it asks for a window: the page made then gets the browser CEF makes for it.
    var makesWindow = false

    init(profile: any BrowserProfile) {
        self.profile = profile
    }

    /// The scripts are kept per configuration: each tab gets its own.
    func forNewTab() -> any BrowserPageConfiguration {
        CEFPageConfiguration(profile: profile)
    }

    func makePage() -> any BrowserPage {
        CEFPage(configuration: self)
    }

    func servesScheme(_: String) -> Bool {
        false
    }

    func authorizeSourceViewer(_: URL) {}
}
