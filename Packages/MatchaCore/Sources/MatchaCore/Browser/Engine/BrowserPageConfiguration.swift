import Foundation

/// What the pages of a tab are made from (WebKit: a `WKWebViewConfiguration`): their profile's data, the app's scripts
/// and schemes, the engine's settings. Every page made from it shares them.
public protocol BrowserPageConfiguration: AnyObject {
    /// For a new tab: itself if no page uses it yet, otherwise a copy (same profile, same settings) whose scripts are
    /// its own, so that the blocker can adjust each page without touching the others (task 6.2).
    func forNewTab() -> any BrowserPageConfiguration
    /// A new page of a tab, with this configuration.
    func makePage() -> any BrowserPage
    /// The profile whose data the pages use.
    var profile: any BrowserProfile { get }
    /// True if the app or the engine serves `scheme` to these pages, beyond the web (the source viewer, extension
    /// pages).
    func servesScheme(_ scheme: String) -> Bool
    /// The source viewer at `url`, which the user had opened, may be shown again (review WB3).
    func authorizeSourceViewer(_ url: URL)
}
