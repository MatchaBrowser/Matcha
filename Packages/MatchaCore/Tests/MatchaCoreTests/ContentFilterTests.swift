import Foundation
@testable import MatchaCore
import Testing

struct ContentFilterTests {
    private func blocks(
        _ filters: String,
        _ url: String,
        from document: String = "https://www.news.example/",
        kind: ContentRequest.Kind = .script,
    ) -> Bool {
        ContentFilter(lists: filters.split(separator: "\n\n").map { Data($0.utf8) })
            .blocks(ContentRequest(url: url, documentURL: document, kind: kind, isInMainFrame: true))
    }

    @Test(arguments: [
        ("||ads.test^", "https://ads.test/a.js", true),
        ("||ads.test^", "https://CDN.Ads.test:8080/a.js", true),
        ("||ads.test^", "https://notads.test/a.js", false),
        ("||ads.test^", "https://news.example/?from=ads.test", false),
        ("||ads.test^", "https://ads.test.example/", false),
        ("||ads.test/js/*/ad^", "https://x.ads.test/js/v2/ad?x=1", true),
        ("||ads.test/js/*/ad^", "https://x.ads.test/js/v2/ad", true),
        ("||ads.test/js/*/ad^", "https://x.ads.test/js/v2/adx", false),
        ("|https://ads.", "https://ads.test/", true),
        ("|https://ads.", "https://news.example/https://ads.", false),
        ("/banner.gif|", "https://a.test/banner.gif", true),
        ("/banner.gif|", "https://a.test/banner.gif?x", false),
        ("-ad-*.gif|", "https://a.test/-ad-1.gif.gif", true),
        ("/ad[0-9]+\\.js/", "https://a.test/ad12.js", true),
        ("/ad[0-9]+\\.js/$image", "https://a.test/ad12.js", false),
        ("*", "data:text/plain,a", false),
    ])
    func `addresses`(filter: String, url: String, isBlocked: Bool) {
        #expect(blocks(filter, url) == isBlocked)
    }

    @Test(arguments: [
        ("/a.js$script", true), ("/a.js$image", false), ("/a.js$~script", false), ("/a.js$~image", true),
        ("/a.js$third-party", true), ("/a.js$1p", false), ("/a.js$~third-party", false),
        ("/a.js$domain=news.example", true), ("/a.js$domain=other.example|~news.example", false),
        ("/a.js$domain=news.*", true), ("/a.js$from=new.*", false),
        ("/a.js$to=ads.test", true), ("/a.js$denyallow=ads.test", false),
        ("/a.js$popup", false), ("/a.js$document", false), ("/a.js$popup,script", true),
        ("/a.js$redirect=noopjs", false), ("/a.js$removeparam=x", false), ("/a.js$unknown", false),
    ])
    func `options`(filter: String, isBlocked: Bool) {
        #expect(blocks(filter, "https://ads.test/a.js") == isBlocked)
    }

    @Test func `exceptions, important filters and cancelled ones`() {
        let url = "https://ads.test/a.js"
        #expect(!blocks("||ads.test^\n\n@@||ads.test/a.js", url))
        #expect(blocks("||ads.test^$important\n@@||ads.test/a.js", url))
        #expect(!blocks("||ads.test^\n@@||news.example^$document", url))
        #expect(blocks("||ads.test^\n@@||news.example^$generichide", url))
        #expect(!blocks("||ads.test^\n\n||ads.test^$badfilter", url))
        #expect(!blocks("||ads.test^$script,3p\n||ads.test^$3p,script,badfilter", url))
    }

    @Test func `other lines are skipped, conditions followed`() {
        let url = "https://ads.test/a.js"
        let filter = ContentFilter(lists: [Data("[Adblock Plus]\n! ads\nads.test##.ad\n##.ads\n||a.test^\r\nb.c.test$image".utf8)])
        #expect(filter.ruleCounts == [4])
        #expect(!blocks("!#if env_firefox\n||ads.test^\n!#endif", url))
        #expect(blocks("!#if env_chromium && !env_mobile\n||ads.test^\n!#else\n@@ads\n!#endif", url))
    }

    @Test func `elements are hidden where the filters say`() {
        let filter = ContentFilter(lists: [Data("""
        ##.ad
        ###banner
        ##a[href^="https://ads."]
        news.example,shop.*##.promo > div
        ~shop.test##.wide
        news.example#@#.ad
        ##.x:has-text(Ad)
        ##+js(noop)
        @@||plain.test^$generichide
        plain.test##.own
        @@||all.test^$elemhide
        """.utf8)])
        func hidden(_ host: String, _ found: [String]? = nil) -> [String] {
            filter.styleSheet(for: "https://\(host)/", found: found).split(separator: "\n")
                .map { String($0.replacing("{display:none!important}", with: "")) }
        }
        let link = #"a[href^="https://ads."]"#
        #expect(hidden("a.test") == [link])
        #expect(hidden("a.test", [".ad", "#banner", ".other", ".wide"]) == ["#banner", ".ad", ".wide"])
        #expect(hidden("www.news.example") == [".promo > div", link])
        #expect(hidden("www.news.example", [".ad"]).isEmpty)
        #expect(hidden("shop.co.uk") == [".promo > div", link])
        #expect(hidden("shop.test", [".wide"]).isEmpty)
        #expect(hidden("plain.test") == [".own"])
        #expect(hidden("plain.test", [".ad"]).isEmpty)
        #expect(hidden("all.test").isEmpty)
    }

    @Test func `scriptlets: names, arguments, exceptions, trust`() {
        let list = Data("""
        a.test,shop.*##+js(set, ads.on, false)
        a.test##+js(aopr, 'x, y')
        a.test##+js(no-xhr-if, /a{1\\,3}/ method:POST)
        a.test##+js(unknown-one, x)
        a.test##+js(trusted-rpfr, a, b)
        b.a.test#@#+js(set-constant, ads.on, false)
        none.a.test#@#+js()
        """.utf8)
        let filter = ContentFilter(lists: [list])
        let script = filter.script(for: "https://a.test/page")
        #expect(script?.contains(#"["set-constant","ads.on","false"]"#) == true)
        #expect(script?.contains(#"["no-xhr-if","\/a{1,3}\/ method:POST"]"#) == true)
        #expect(script?.contains(#""a","b"]"#) == false)
        #expect(filter.script(for: "https://shop.co.uk/")?.contains("ads.on") == true)
        #expect(filter.script(for: "https://b.a.test/")?.contains("ads.on") == false)
        #expect(filter.script(for: "https://none.a.test/") == nil)
        #expect(filter.script(for: "https://other.test/") == nil)
        let trusted = ContentFilter(lists: [list], trusted: [0])
        #expect(trusted.script(for: "https://a.test/")?.contains(#"["trusted-replace-fetch-response","a","b"]"#) == true)
    }

    @Test func `a domain of e-mail trackers only loses its images`() {
        #expect(blocks("email.shop.test$image", "https://email.shop.test/o/1", kind: .image))
        #expect(!blocks("email.shop.test$image", "https://email.shop.test/o/1"))
    }

    /// What files a filter must be in every address it matches.
    @Test(arguments: [
        (#"^[^:]+://+([^:/]+\.)?ads\.test[/:]"#, ["://", "ads.test"]),
        ("banners?/ad", ["banner", "/ad"]),
        (#"a{2}bcd\d+ef"#, ["bcd", "ef"]),
        ("one|two", []),
        (".*", []),
    ])
    func `required texts`(expression: String, expected: [String]) {
        #expect(FilterIndex.requiredTexts(in: expression) == expected.map { Array($0.utf8) })
    }
}
