import CEFBridge
import Foundation
import MatchaCore
import Testing

/// What the contract's tests need from CEF: documents served by the test site, scripts of the page's own world run by the
/// DevTools protocol.
@MainActor
struct CEFEngineHarness: EngineHarness {
    private let site = CEFTestEngine.site

    var engine: any BrowserEngine {
        CEFTestEngine.engine
    }

    var address: URL {
        site.url("/contract")
    }

    var pendingAddress: URL {
        site.url("/pending")
    }

    func makeConfiguration() -> any BrowserPageConfiguration {
        engine.makeConfiguration(for: engine.makeEphemeralProfile())
    }

    func show(_ address: URL, title: String, in tab: BrowserTab) async throws {
        site.pages[address.path()] = "<!doctype html><title>\(title)</title>"
        tab.makePageIfNeeded().loadAddress(address)
        try await waitUntil { tab.title == title && !tab.isLoading && tab.documentURL == address }
    }

    func startPageNavigation(to address: URL, in tab: BrowserTab) async throws {
        try await Self.evaluate("location.href = '\(address.absoluteString)'; true", in: tab.makePageIfNeeded())
    }

    func post(_ body: String, to name: String, from world: PageScript.World, in page: any BrowserPage) async throws -> Any? {
        switch world {
        case let .app(world):
            return try await page.callScript(
                "return await __matcha.recipient(name).request(body);",
                arguments: ["name": name, "body": body],
                in: nil,
                world: world,
            )
        case .page:
            // Everything a page could find of the app's.
            try await Self.evaluate("""
            for (const key of Object.getOwnPropertyNames(window).filter(key => key.startsWith('__matcha'))) {
                try { window[key].recipient('\(name)').post('\(body)'); } catch {}
                try { window[key]('\(body)'); } catch {}
            }
            """, in: page)
            return nil
        }
    }

    /// Runs `source` in the page's own world.
    static func evaluate(_ source: String, in page: any BrowserPage) async throws {
        let view = try #require(page.platformView as? MCEFBrowserView)
        await withCheckedContinuation { continuation in
            view.runDevToolsMethod("Runtime.evaluate", parameters: ["expression": source], session: nil) { _ in
                continuation.resume()
            }
        }
    }
}
