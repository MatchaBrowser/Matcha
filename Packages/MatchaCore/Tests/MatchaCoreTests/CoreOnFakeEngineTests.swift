import Foundation
import MatchaCore
import MatchaShared
import MatchaTestSupport
import Testing

/// The core on the fake engine (task 14.9), without WebKit: tabs, their host's navigation delegate, sleep, the app's
/// scripts and the notes editor work from the engine contract alone.
@MainActor
struct CoreOnFakeEngineTests {
    private let engine = FakeBrowserEngine()
    private let manager: TabManager

    init() {
        manager = TabManager(profile: engine.makeEphemeralProfile(), services: SessionServices(engine: engine))
    }

    private static let first = testURL("https://first.example/page")
    private static let second = testURL("https://second.example/page")

    private func page(of tab: BrowserTab) throws -> FakeBrowserPage {
        try #require(tab.webPage as? FakeBrowserPage)
    }

    /// A tab showing `first`.
    private func openTab() throws -> (BrowserTab, FakeBrowserPage) {
        let tab = manager.newTab(url: Self.first)
        let page = try page(of: tab)
        page.commit(title: "First")
        page.finish()
        return (tab, page)
    }

    private func link(to url: URL, in page: FakeBrowserPage, modifiers: KeyModifiers = []) -> PageNavigationAction {
        PageNavigationAction(
            url: url,
            kind: .linkActivated,
            modifiers: modifiers,
            mouseButtons: 1,
            targetFrame: page.frame(),
            sourceFrame: page.frame(),
            shouldPerformDownload: false,
        )
    }

    @Test func `a tab follows what its page reports`() throws {
        let tab = manager.newTab(url: Self.first)
        let page = try page(of: tab)
        #expect(page.requestedLoads == [Self.first])
        #expect(tab.isLoading)
        page.commit(title: "First")
        page.finish()
        #expect(tab.title == "First")
        #expect(tab.documentURL == Self.first)
        #expect(!tab.isLoading)

        page.show(Self.second, title: "Second")
        #expect(tab.canGoBack)
        tab.goBack()
        #expect(tab.documentURL == Self.first)
        #expect(tab.canGoForward)
    }

    @Test func `a command-click opens a background tab after its page`() throws {
        let (tab, page) = try openTab()
        var decisions: [PageNavigationDecision] = []
        manager.coordinator.page(page, decidePolicyFor: link(to: Self.second, in: page, modifiers: .command)) { decisions.append($0) }
        #expect(decisions == [.cancel])
        #expect(manager.todayTabs.count == 2)
        #expect(manager.selectedTab === tab)
        let opened = try #require(manager.todayTabs.first { $0 !== tab })
        #expect(try self.page(of: opened).requestedLoads == [Self.second])

        decisions = []
        manager.coordinator.page(page, decidePolicyFor: link(to: Self.second, in: page)) { decisions.append($0) }
        #expect(decisions == [.allow])
    }

    @Test func `a window the page opens becomes a tab, and window.close() closes it`() throws {
        let (tab, page) = try openTab()
        let action = PageNavigationAction(
            url: Self.second,
            kind: .other,
            modifiers: [],
            mouseButtons: 0,
            targetFrame: nil,
            sourceFrame: page.frame(),
            shouldPerformDownload: false,
        )
        let opened = try #require(manager.coordinator.page(
            page,
            requestsWindowWith: page.pageConfiguration,
            for: action,
            features: PopupWindowFeatures(),
        ))
        #expect(manager.todayTabs.count == 2)
        #expect(manager.selectedTab?.webPage === opened)
        #expect(manager.selectedTab?.openerID == tab.id)

        manager.coordinator.pageDidRequestClose(opened)
        #expect(manager.todayTabs.count == 1)
    }

    @Test func `the camera waits in the banner of the page that asks`() throws {
        let (tab, page) = try openTab()
        var answers: [Bool] = []
        manager.sitePermissions = SitePermissionScope(store: SitePermissionStore(context: nil), profileID: nil)
        let origin = FrameOrigin(scheme: "https", host: "first.example", port: 0)
        manager.coordinator.page(page, requestsMedia: [.camera], origin: origin, from: page.frame()) { answers.append($0) }
        #expect(tab.permissionPrompts.current?.asked == [.camera])
        #expect(answers.isEmpty)
        tab.permissionPrompts.denyAll()
        #expect(answers == [false])
    }

    @Test func `a tab put to sleep comes back with its history`() throws {
        let (tab, page) = try openTab()
        page.show(Self.second, title: "Second")
        tab.suspend(snapshot: nil)
        #expect(tab.webPage == nil)
        #expect(page.isMediaSuspended)

        let resumed = try #require(tab.makePageIfNeeded() as? FakeBrowserPage)
        #expect(resumed !== page)
        #expect(resumed.currentHistoryURL == Self.second)
        #expect(resumed.canGoBack)
        #expect(resumed.requestedLoads.isEmpty)
    }

    @Test func `the app's scripts reach their recipients from their world only`() throws {
        let (tab, page) = try openTab()
        let report: [String: Any] = ["frame": "main", "audible": true]
        page.post(report, to: PageAudioScript.handlerName, from: .page)
        #expect(!tab.isPlayingAudio)
        page.post(report, to: PageAudioScript.handlerName, from: .app(PageAudioScript.world))
        #expect(tab.isPlayingAudio)
    }

    @Test func `the notes editor runs on the engine's page of the app`() throws {
        let editor = NoteEditor(store: NoteStore(context: nil), engine: engine)
        let page = try #require(editor.page as? FakeBrowserPage)
        #expect(page.requestedLoads == [testURL(NoteEditorResources.pageAddress)])
        #expect(page.configuration.servesScheme(NoteEditorResources.scheme))
        #expect(page.configuration.scripts.scripts.contains { $0.world == .app(NoteEditorScript.world) })
        #expect(page.configuration.scripts.reaches(NoteEditorScript.handlerName, from: .app(NoteEditorScript.world)))
        #expect(!page.configuration.scripts.reaches(NoteEditorScript.handlerName, from: .page))
    }
}
