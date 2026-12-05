import Foundation
import MatchaCore

/// What a contract test needs from an engine beyond the contract: showing a document, a page's own navigation, a
/// script posting from a world.
@MainActor
protocol EngineHarness {
    var engine: any BrowserEngine { get }
    /// Where the tests show their document, and an address of the same site that never answers.
    var address: URL { get }
    var pendingAddress: URL { get }
    /// What the tabs' pages are made from.
    func makeConfiguration() -> any BrowserPageConfiguration
    /// Shows a document at `address`, titled `title`, in the tab's page, and waits until it is displayed.
    func show(_ address: URL, title: String, in tab: BrowserTab) async throws
    /// The page itself starts loading `address` (a link, a script), which never finishes.
    func startPageNavigation(to address: URL, in tab: BrowserTab) async throws
    /// A script of `world` in the page's main frame posts `body` to `name`; for an answering recipient, its answer.
    func post(_ body: String, to name: String, from world: PageScript.World, in page: any BrowserPage) async throws -> Any?
}
