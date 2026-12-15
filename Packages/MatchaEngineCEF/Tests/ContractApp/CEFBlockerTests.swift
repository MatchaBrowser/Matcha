import Foundation
@testable import MatchaCore
import MatchaEngineCEF
import Testing

/// The blocker of CEF (task 15.7): the app allows or refuses each request of a page.
@MainActor
@Suite(.webKit)
struct CEFBlockerTests {
    private let site = CEFTestEngine.site
    private let page: any BrowserPage

    init() {
        let engine = CEFTestEngine.engine
        page = engine.makeConfiguration(for: engine.makeEphemeralProfile()).makePage()
        site.pages["/ad.js"] = "document.title += ' ad';"
        site.pages["/ok.js"] = "document.title += ' ok';"
        site.pages["/ad-frame"] = "<script>top.postMessage('frame', '*')</script>"
        site.redirections["/moved.js"] = "/ad.js"
        site.pages["/blocker"] = """
        <!doctype html><title>page</title><script>onmessage = event => document.title += ' ' + event.data;</script>\
        <script src='/ad.js'></script><script src='/moved.js'></script><iframe src='/ad-frame'></iframe><script src='/ok.js'></script>
        """
    }

    private func load(expecting title: String) async throws {
        page.loadAddress(site.url("/blocker"))
        try await waitUntil { page.title?.hasSuffix(title) == true && !page.isLoading }
    }

    @Test func `blocked requests never leave, redirections and frames included`() async throws {
        let rules = ContentFilter(lists: [Data("/ad.\n/ad-".utf8)])
        page.pageScripts.addContentRules(rules)
        let before = site.requests.count
        try await load(expecting: "ok")
        #expect(page.title == "page ok")
        #expect(!site.requests[before...].contains { $0.hasPrefix("/ad") })

        page.pageScripts.removeContentRules(rules)
        page.reloadPageFromOrigin()
        try await waitUntil { page.title?.contains("frame") == true && page.title?.contains("ad ad") == true }
    }

    @Test func `the elements the lists name are hidden, later ones too`() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("FilterLists-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        var store = FilterListStore(directory: directory)
        store.lists = Array(FilterList.all.prefix(1))
        store.load = { request in
            let response = request.url.flatMap { HTTPURLResponse(url: $0, statusCode: 200, httpVersion: nil, headerFields: nil) }
            return (Data("! List\n##.ad\n##div[data-ad]".utf8), response)
        }
        site.pages["/elements"] = """
        <!doctype html><title>page</title><meta http-equiv='Content-Security-Policy' content="style-src 'none'">\
        <p class=ad>1</p><div data-ad>2</div><p class=text>3</p><script>
        setTimeout(() => document.body.insertAdjacentHTML('beforeend', '<section><p class=ad>4</p></section>'), 100);
        const shown = () => [...document.querySelectorAll('p, div')].filter(e => e.offsetHeight).map(e => e.textContent);
        setInterval(() => document.title = shown(), 50);
        </script>
        """
        let service = ContentBlockerService(defaults: nil)
        service.start(filterLists: store)
        try await waitUntil { service.hasLists }
        let url = site.url("/elements")
        service.prepare(page, for: url, scope: nil)
        page.loadAddress(url)
        try await waitUntil { page.title == "3" }
        try await Task.sleep(for: .milliseconds(400))
        #expect(page.title == "3")
    }

    @Test func `scriptlets change what the page finds, before its scripts`() async throws {
        site.pages["/player"] = #"{"ads":[1],"video":"v","items":[{"ad":1},{"id":2}]}"#
        site.pages["/beacon"] = "sent"
        site.pages["/scriptlets"] = """
        <!doctype html><title>page</title><script>
        const log = [];
        var config = { ads: [1], name: 'n' };
        log.push(String(config.ads), config.name);
        try { window.tracker; log.push('read'); } catch { log.push('aborted'); }
        log.push(Object.keys(JSON.parse('{"ads":1,"b":2}')).join());
        </script><script>log.push('ANTI-BLOCKER')</script><script>
        setTimeout(() => log.push('nag'), 10);
        (async () => {
            const player = await (await fetch('/player')).json();
            log.push(Object.keys(player).join(), player.items.length);
            log.push(await (await fetch('/beacon')).text() === '' ? 'empty' : 'sent');
            const request = new XMLHttpRequest();
            request.open('GET', '/player');
            request.onload = () => setTimeout(() => {
                log.push(request.responseText.includes('no_ads'));
                document.title = log.join(' ');
            }, 50);
            request.send();
        })();
        </script>
        """
        let host = site.url("/").host() ?? ""
        let calls = [
            "set, config.ads, undefined", "aopr, tracker", "json-prune, ads", "rmnt, script, ANTI-BLOCKER", "nostif, nag",
            "json-prune-fetch-response, ads items.[-].ad, , propsToMatch, /player", "no-fetch-if, /beacon",
            "trusted-replace-xhr-response, '\"ads\"', '\"no_ads\"', /player",
        ]
        let list = calls.map { "\(host)##+js(\($0))" }.joined(separator: "\n")
        let rules = ContentFilter(lists: [Data(list.utf8)], trusted: [0])
        page.pageScripts.addContentRules(rules)
        page.loadAddress(site.url("/scriptlets"))
        try await waitUntil { page.title?.hasPrefix("undefined") == true }
        #expect(page.title == "undefined n aborted b video,items 1 empty true")

        page.pageScripts.removeContentRules(rules)
        page.reloadPageFromOrigin()
        try await waitUntil { page.title?.hasPrefix("1 n read") == true }
    }

    @Test func `the first address of a page waits for the lists`() async throws {
        let engine = try #require(CEFTestEngine.engine as? CEFEngine)
        let (stream, continuation) = AsyncStream.makeStream(of: Void.self)
        engine.waitBeforeFirstLoad { for await _ in stream {} }
        defer { engine.waitBeforeFirstLoad {} }
        let late = engine.makeConfiguration(for: engine.makeEphemeralProfile()).makePage()
        site.pages["/late"] = "<!doctype html><title>late</title>"
        late.loadAddress(site.url("/late"))
        try await Task.sleep(for: .milliseconds(500))
        #expect(!site.requests.contains("/late"))
        continuation.finish()
        try await waitUntil { late.title == "late" }
    }

    @Test func `the main document is never blocked`() async throws {
        let rules = ContentFilter(lists: [Data("|http".utf8)])
        page.pageScripts.addContentRules(rules)
        try await load(expecting: "page")
        #expect(page.title == "page")
    }
}
