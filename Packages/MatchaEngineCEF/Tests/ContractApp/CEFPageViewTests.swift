import AppKit
import MatchaCore
import Testing

/// The view of a CEF page in a window.
@MainActor
@Suite(.webKit)
struct CEFPageViewTests {
    @Test func `a page shown before CEF made its browser fills its view`() async throws {
        let engine = CEFTestEngine.engine
        let site = CEFTestEngine.site
        site.pages["/size"] = "<!doctype html><title>size</title>"
        let page = engine.makeConfiguration(for: engine.makeEphemeralProfile()).makePage()
        let view = try #require(page.platformView as? NSView)
        view.frame = NSRect(x: 0, y: 0, width: 640, height: 480)
        page.loadAddress(site.url("/size"))
        try await waitUntil { page.title == "size" }
        #expect(view.subviews.map(\.frame) == [view.bounds])
    }
}
