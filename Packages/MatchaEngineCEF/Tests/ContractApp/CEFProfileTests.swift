import Foundation
import MatchaCore
import Testing

/// Profiles of CEF (task 15.6): their data apart, erased for one website or all of them.
@MainActor
@Suite(.webKit)
struct CEFProfileTests {
    private static let empty = "||0"
    private static let full = "a=1|v|1"
    private let engine = CEFTestEngine.engine
    private let site = CEFTestEngine.site
    private let world = ScriptWorld(name: "MatchaProfileTests")

    private func open(_ profile: any BrowserProfile, host: String = "127.0.0.1") async throws -> any BrowserPage {
        site.pages["/data"] = "<!doctype html><title>data</title>"
        let page = engine.makeConfiguration(for: profile).makePage()
        page.loadAddress(site.url("/data", host: host))
        try await waitUntil { page.title == "data" && !page.isLoading }
        return page
    }

    private func store(in page: any BrowserPage) async throws {
        _ = try await page.callScript("""
        document.cookie = 'a=1; max-age=9999';
        localStorage.setItem('k', 'v');
        await new Promise(done => { const open = indexedDB.open('db'); open.onsuccess = () => { open.result.close(); done(); }; });
        """, arguments: [:], in: nil, world: world)
    }

    private func stored(in page: any BrowserPage) async throws -> String? {
        try await page.callScript(
            "return [document.cookie, localStorage.getItem('k'), (await indexedDB.databases()).length].join('|');",
            arguments: [:], in: nil, world: world,
        ) as? String
    }

    @Test func `each profile has its own data, and private ones too`() async throws {
        let profile = engine.makeProfile(id: UUID())
        let page = try await open(profile)
        try await store(in: page)
        #expect(try await stored(in: open(profile)) == Self.full)
        #expect(try await stored(in: open(engine.makeProfile(id: UUID()))) == Self.empty)
        #expect(try await stored(in: open(engine.defaultProfile())) == Self.empty)
        #expect(try await stored(in: open(engine.makeEphemeralProfile())) == Self.empty)
    }

    @Test func `one website's data are erased without the others'`() async throws {
        let profile = engine.makeProfile(id: UUID())
        let erased = try await open(profile)
        let kept = try await open(profile, host: "localhost")
        try await store(in: erased)
        try await store(in: kept)
        #expect(await profile.removeData(forHost: "127.0.0.1") > 0)
        #expect(try await stored(in: erased) == Self.empty)
        #expect(try await stored(in: kept) == Self.full)
        await profile.removeAllData()
        #expect(try await stored(in: kept) == Self.empty)
    }

    /// The storage of a website shown inside another one is kept apart, and belongs to it.
    @Test func `a frame's data go with its website`() async throws {
        site.pages["/frame"] = """
        <script>onmessage = event => {
            if (event.data === 'set') { localStorage.setItem('f', 'v'); }
            top.postMessage('frame ' + localStorage.getItem('f'), '*');
        };</script>
        """
        site.pages["/framing"] = """
        <!doctype html><title>framing</title><script>onmessage = event => document.title = event.data;</script>\
        <iframe src='\(site.url("/frame", host: "localhost"))' onload="this.contentWindow.postMessage('set', '*')"></iframe>
        """
        let profile = engine.makeProfile(id: UUID())
        let page = engine.makeConfiguration(for: profile).makePage()
        page.loadAddress(site.url("/framing"))
        try await waitUntil { page.title == "frame v" && !page.isLoading }
        let ask = "document.title = ''; frames[0].postMessage('get', '*'); true"
        _ = await profile.removeData(forHost: "127.0.0.1")
        try await CEFEngineHarness.evaluate(ask, in: page)
        try await waitUntil { page.title == "frame v" }
        _ = await profile.removeData(forHost: "localhost")
        try await CEFEngineHarness.evaluate(ask, in: page)
        try await waitUntil { page.title == "frame null" }
    }

    @Test func `a deleted profile loses its data now, its folder at the next launch`() async throws {
        let id = UUID()
        let page = try await open(engine.makeProfile(id: id))
        try await store(in: page)
        await #expect(throws: (any Error).self) { try await engine.removeStoredProfile(id: id) }
        #expect(try await stored(in: page) == Self.empty)
    }
}
