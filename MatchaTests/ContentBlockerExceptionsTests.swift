import Foundation
@testable import Matcha
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import Testing

/// Blocker exceptions (task 6.2), without a web page: site of an address, sites read back, saving in the settings
/// or in memory only; views of a session (saved, or in memory for a private window).
@MainActor
struct ContentBlockerExceptionsTests {
    private let testDefaults = TestDefaults("ContentBlockerExceptionsTests")
    private let defaults: UserDefaults

    init() throws {
        defaults = testDefaults.make()
    }

    @Test(arguments: [
        ("https://www.example.com/a?b#c", "example.com"),
        ("http://example.com:8080/", "example.com"),
        ("https://mail.google.com/", "google.com"),
        ("https://news.bbc.co.uk/", "bbc.co.uk"),
        ("https://EXAMPLE.com./", "example.com"),
        ("http://localhost:3000/", "localhost"),
        ("http://192.168.1.10/", "192.168.1.10"),
    ])
    func `the site of an address is its registrable domain`(address: String, expected: String) {
        #expect(ContentBlockerExceptions.site(for: URL(string: address)) == expected)
    }

    @Test(arguments: ["about:blank", "file:///Users/moi/page.html", "obtest://pages/x", "data:text/html,salut"])
    func `no site outside the web`(address: String) {
        #expect(ContentBlockerExceptions.site(for: URL(string: address)) == nil)
    }

    @Test func `sites are normalized and odd values refused`() {
        #expect(ContentBlockerExceptions.normalized(" Example.COM. ") == "example.com")
        for value in ["", "  ", "exa mple.com", "example.com/page", "https://example.com", ".example.com", "a@b.com"] {
            #expect(ContentBlockerExceptions.normalized(value) == nil)
        }
    }

    @Test func `exceptions are saved in the settings and read back`() {
        let exceptions = ContentBlockerExceptions(defaults: defaults)
        #expect(exceptions.set(true, forSite: "b.com"))
        #expect(exceptions.set(true, forSite: "A.com"))
        #expect(!exceptions.set(true, forSite: "a.com"))
        #expect(defaults.stringArray(forKey: ContentBlockerExceptions.defaultsKey) == ["a.com", "b.com"])
        #expect(ContentBlockerExceptions(defaults: defaults).sortedSites == ["a.com", "b.com"])
        #expect(exceptions.set(false, forSite: "a.com"))
        #expect(exceptions.set(false, forSite: "b.com"))
        #expect(!exceptions.set(false, forSite: "b.com"))
        #expect(defaults.object(forKey: ContentBlockerExceptions.defaultsKey) == nil)
    }

    @Test func `odd saved values are ignored`() {
        defaults.set(["example.com", "pas un site", "", "EXAMPLE.com"], forKey: ContentBlockerExceptions.defaultsKey)
        #expect(ContentBlockerExceptions(defaults: defaults).sortedSites == ["example.com"])
    }

    @Test func `without settings nothing is written`() {
        let exceptions = ContentBlockerExceptions(defaults: nil)
        exceptions.set(true, forSite: "example.com")
        #expect(exceptions.contains("example.com"))
        #expect(defaults.object(forKey: ContentBlockerExceptions.defaultsKey) == nil)
    }

    @Test func `the main session saves its exceptions`() {
        let service = ContentBlockerService(defaults: defaults)
        let scope = ContentBlockerScope(service: service, savesExceptions: true)
        scope.setBlocks(false, onSite: "Example.com")
        #expect(scope.isExcepted(site: "example.com"))
        #expect(service.exceptions.contains("example.com"))
        #expect(defaults.stringArray(forKey: ContentBlockerExceptions.defaultsKey) == ["example.com"])
        scope.setBlocks(true, onSite: "example.com")
        #expect(!scope.isExcepted(site: "example.com"))
        #expect(service.exceptions.sites.isEmpty)
    }

    /// Private window: it follows the saved exceptions, but its changes stay its own.
    @Test func `a private session keeps its changes in memory`() {
        let service = ContentBlockerService(defaults: defaults)
        service.setException(true, forSite: "saved.com")
        let main = ContentBlockerScope(service: service, savesExceptions: true)
        let privateScope = ContentBlockerScope(service: service, savesExceptions: false)
        #expect(privateScope.isExcepted(site: "saved.com"))

        privateScope.setBlocks(false, onSite: "visited.com")
        privateScope.setBlocks(true, onSite: "saved.com")
        #expect(privateScope.isExcepted(site: "visited.com"))
        #expect(!privateScope.isExcepted(site: "saved.com"))
        #expect(!main.isExcepted(site: "visited.com"))
        #expect(main.isExcepted(site: "saved.com"))
        #expect(defaults.stringArray(forKey: ContentBlockerExceptions.defaultsKey) == ["saved.com"])
    }

    /// A private window and a test store never save an exception; tabs and sign-in windows go through their
    /// session's blocker.
    @Test func `sessions give their scope to their pages`() throws {
        let blocker = ContentBlockerService(defaults: nil)
        var services = SessionServices.withPopupWindows()
        services.contentBlocker = blocker
        let privateSession = BrowserSession.makePrivate(services: services)
        #expect(privateSession.contentBlocking?.savesExceptions == false)
        let session = try BrowserSession(container: BrowserSchema.makeContainer(inMemory: true), services: services)
        #expect(session.contentBlocking?.savesExceptions == false)
        #expect(session.contentBlocking?.service === blocker)
        #expect(session.spaces.allSatisfy { $0.tabManager.contentBlocking === session.contentBlocking })
        #expect(session.popupWindows?.contentBlocking === session.contentBlocking)
        let profile: ProfileRecord = try #require(session.profiles.first)
        let space = session.addSpace(in: profile)
        #expect(space.tabManager.contentBlocking === session.contentBlocking)
    }

    /// Set aside (audit C5): no blocker for the pages.
    @Test func `an unavailable blocker leaves pages alone`() throws {
        let session = try BrowserSession(container: BrowserSchema.makeContainer(inMemory: true), services: SessionServices())
        #expect(session.contentBlocking == nil)
        #expect(session.spaces.allSatisfy { $0.tabManager.contentBlocking == nil })
        #expect(AppEnvironment().contentBlocker == nil || ContentBlockerService.isAvailable)
    }

    @Test func `the global switch is saved and on by default`() {
        #expect(ContentBlockerService(defaults: nil).isEnabled)
        let service = ContentBlockerService(defaults: defaults)
        #expect(service.isEnabled)
        service.isEnabled = false
        #expect(defaults.object(forKey: BrowserSettings.Key.blocksAdsAndTrackers) as? Bool == false)
        #expect(!ContentBlockerService(defaults: defaults).isEnabled)
        #expect(!BrowserSettings.blocksAdsAndTrackers(in: defaults))
        defaults.set("YES", forKey: BrowserSettings.Key.blocksAdsAndTrackers)
        #expect(BrowserSettings.blocksAdsAndTrackers(in: defaults))
    }
}
