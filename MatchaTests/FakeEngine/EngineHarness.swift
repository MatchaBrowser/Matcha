import Foundation
@testable import Matcha
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import Testing
import WebKit

/// The engines the contract tests run on (task 14.9): the same tests, the fake engine and WebKit's adapter.
nonisolated enum EngineKind: String, CaseIterable, Sendable, CustomTestStringConvertible {
    case fake
    case webKit

    var testDescription: String {
        rawValue
    }
}

/// What a contract test needs from an engine beyond the contract: showing a document, a page's own navigation, a
/// script posting from a world.
@MainActor
protocol EngineHarness {
    var engine: any BrowserEngine { get }
    /// What the tabs' pages are made from.
    func makeConfiguration() -> any BrowserPageConfiguration
    /// Shows a document at `address`, titled `title`, in the tab's page, and waits until it is displayed.
    func show(_ address: URL, title: String, in tab: BrowserTab) async throws
    /// The page itself starts loading `address` (a link, a script), which never finishes.
    func startPageNavigation(to address: URL, in tab: BrowserTab) async throws
    /// A script of `world` in the page's main frame posts `body` to `name`; for an answering recipient, its answer.
    func post(_ body: String, to name: String, from world: PageScript.World, in page: any BrowserPage) async throws -> Any?
}

@MainActor
func makeHarness(_ kind: EngineKind) -> any EngineHarness {
    switch kind {
    case .fake: FakeEngineHarness()
    case .webKit: WebKitEngineHarness()
    }
}

@MainActor
struct FakeEngineHarness: EngineHarness {
    private let fake = FakeBrowserEngine()

    var engine: any BrowserEngine {
        fake
    }

    func makeConfiguration() -> any BrowserPageConfiguration {
        fake.makeConfiguration(for: fake.makeEphemeralProfile())
    }

    private func page(of tab: BrowserTab) throws -> FakeBrowserPage {
        try #require(tab.makePageIfNeeded() as? FakeBrowserPage)
    }

    func show(_ address: URL, title: String, in tab: BrowserTab) async throws {
        try page(of: tab).show(address, title: title)
    }

    func startPageNavigation(to address: URL, in tab: BrowserTab) async throws {
        try page(of: tab).startNavigation(to: address)
    }

    func post(_ body: String, to name: String, from world: PageScript.World, in page: any BrowserPage) async throws -> Any? {
        let page = try #require(page as? FakeBrowserPage)
        // Like WebKit, a script of the app that posts to a recipient it doesn't have fails.
        if case .app = world, !page.configuration.scripts.reaches(name, from: world) {
            throw FakeScriptError.noRecipient
        }
        var answer: Any?
        page.post(body, to: name, from: world) { value, _ in answer = value }
        return answer
    }
}

/// A script posted to a recipient that isn't there.
nonisolated enum FakeScriptError: Error {
    case noRecipient
}

/// A scheme whose loads never answer: a navigation that stays pending.
final class StallingSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "matcha-stall"
    private var tasks: [any WKURLSchemeTask] = []

    func webView(_: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
        tasks.append(urlSchemeTask)
    }

    func webView(_: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {
        tasks.removeAll { $0 === urlSchemeTask }
    }
}

@MainActor
struct WebKitEngineHarness: EngineHarness {
    private let factory = WebConfigurationFactory()

    var engine: any BrowserEngine {
        factory
    }

    func makeConfiguration() -> any BrowserPageConfiguration {
        let configuration = factory.makeConfiguration(websiteDataStore: .nonPersistent())
        configuration.setURLSchemeHandler(StallingSchemeHandler(), forURLScheme: StallingSchemeHandler.scheme)
        return configuration
    }

    func show(_ address: URL, title: String, in tab: BrowserTab) async throws {
        tab.makeWebViewIfNeeded().loadHTMLString("<html><head><title>\(title)</title></head><body></body></html>", baseURL: address)
        try await waitUntil { tab.title == title && !tab.isLoading && tab.documentURL == address }
    }

    func startPageNavigation(to address: URL, in tab: BrowserTab) async throws {
        let webView = tab.makeWebViewIfNeeded()
        _ = try await webView.callAsyncJavaScript(
            "location.href = to; return true;",
            arguments: ["to": address.absoluteString],
            contentWorld: .page,
        )
    }

    func post(_ body: String, to name: String, from world: PageScript.World, in page: any BrowserPage) async throws -> Any? {
        switch world {
        case let .app(world):
            return try await page.callScript(
                "return await window.webkit.messageHandlers[name].postMessage(body);",
                arguments: ["name": name, "body": body],
                in: nil,
                world: world,
            )
        case .page:
            let webView = try #require(page as? WKWebView)
            return try await webView.callAsyncJavaScript(
                "window.webkit?.messageHandlers?.[name]?.postMessage(body); return null;",
                arguments: ["name": name, "body": body],
                contentWorld: .page,
            )
        }
    }
}
