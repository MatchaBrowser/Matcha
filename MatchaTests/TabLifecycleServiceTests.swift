import Foundation
@testable import Matcha
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import Testing
import WebKit

/// Suspension of a session's tabs (task 5.6): what is visible, when and what to suspend.
@MainActor
@Suite(.webKit)
struct TabLifecycleServiceTests {
    private let session: BrowserSession
    private let model: WindowModel
    private let service: TabLifecycleService
    private let clock = TestClock()
    private let fakes = FakeTabProbes()
    private let settings = SettingsBox()

    /// Setting that can be changed during a test.
    @MainActor
    final class SettingsBox {
        var delay: Duration? = .seconds(30 * 60)
    }

    init() throws {
        session = try BrowserSession(container: BrowserSchema.makeContainer(inMemory: true), services: .withPopupWindows())
        model = WindowModel(session: session, defaults: nil)
        service = session.tabLifecycle
        service.settings = { [settings] in TabSuspensionSettings(delay: settings.delay, checkInterval: .seconds(3600)) }
        service.now = { [clock] in clock.now }
        service.probes = fakes.probes()
        service.listensToMemoryPressure = false
        service.windowDidAppear(model)
    }

    private var manager: TabManager {
        model.space.tabManager
    }

    /// Opens `count` tabs; the last one is selected, the others are hidden from now on.
    private func openTabs(_ count: Int) -> [BrowserTab] {
        let tabs = (0 ..< count).map { _ in manager.newTab() }
        service.refreshVisibility()
        return tabs
    }

    @Test func `hidden time follows the selection`() async throws {
        let tabs = openTabs(2)
        #expect(service.hiddenSince(tabs[0]) == fixedNow)
        #expect(service.hiddenSince(tabs[1]) == nil)

        clock.advance(60)
        manager.select(tabs[0])
        // Change tracking: noted at the time of the change, without waiting for a check.
        try await waitUntil { service.hiddenSince(tabs[1]) != nil }
        #expect(service.hiddenSince(tabs[1]) == fixedNow.addingTimeInterval(60))
        #expect(service.hiddenSince(tabs[0]) == nil)
    }

    @Test func `every pane of the displayed split is visible`() {
        let tabs = openTabs(3)
        #expect(manager.openInSplit(tabs[0]))
        service.refreshVisibility()
        #expect(service.hiddenSince(tabs[0]) == nil)
        #expect(service.hiddenSince(tabs[2]) == nil)
        #expect(service.hiddenSince(tabs[1]) == fixedNow)
    }

    @Test func `the selected tab of a Space that is not shown is hidden`() {
        let first = openTabs(1)[0]
        clock.advance(10)
        model.newSpace()
        service.refreshVisibility()
        #expect(service.hiddenSince(first) == fixedNow.addingTimeInterval(10))
    }

    @Test func `closing the window hides its tabs`() {
        let tab = openTabs(1)[0]
        #expect(service.hiddenSince(tab) == nil)
        service.windowDidDisappear(model)
        service.refreshVisibility()
        #expect(service.hiddenSince(tab) == fixedNow)
        service.windowDidAppear(model)
        service.refreshVisibility()
        #expect(service.hiddenSince(tab) == nil)
    }

    @Test func `tabs hidden longer than the delay are suspended, never the displayed one`() async {
        let tabs = openTabs(2)
        clock.advance(20 * 60)
        // The second tab has been hidden for 20 minutes; the new one is shown.
        let shown = openTabs(1)[0]
        clock.advance(11 * 60)

        #expect(await service.check(.inactivity) == 1)
        #expect(tabs[0].suspension.isSuspended)
        #expect(tabs[0].suspension.snapshot != nil)
        #expect(!tabs[1].suspension.isSuspended)
        #expect(tabs[1].isLoaded)
        #expect(shown.isLoaded)
        #expect(fakes.snapshotRequests == 1)
        // Already suspended: nothing more.
        #expect(await service.check(.inactivity) == 0)
    }

    /// Camera and microphone: `TabSuspensionPolicyTests` (WebKit does not simulate them).
    @Test func `tabs playing media or asking for a permission are kept`() async throws {
        let tabs = openTabs(3)
        fakes.playing = try [ObjectIdentifier(#require(tabs[0].webView))]
        tabs[1].permissionPrompts.enqueue(.test([.camera], scope: nil, response: PermissionRecorder().response()))
        clock.advance(3600)

        #expect(await service.check(.memoryCritical) == 0)
        let allLoaded = tabs.allSatisfy(\.isLoaded)
        #expect(allLoaded)
    }

    /// Task 5.10: the speaker icon is enough, without waiting for WebKit's answer.
    @Test func `a tab whose page plays sound is kept without asking WebKit`() async {
        let tabs = openTabs(2)
        tabs[0].audio.receive(PageAudioReport(frame: "main", isAudible: true))
        clock.advance(31 * 60)
        #expect(await service.check(.inactivity) == 0)
        #expect(tabs[0].isLoaded)
        #expect(fakes.mediaRequests == 0)

        // No more sound: WebKit is asked again.
        tabs[0].audio.reset()
        #expect(await service.check(.inactivity) == 1)
        #expect(fakes.mediaRequests == 1)
    }

    @Test func `never suspends nothing, even under memory pressure`() async {
        let tabs = openTabs(2)
        settings.delay = nil
        clock.advance(24 * 3600)
        #expect(await service.check(.inactivity) == 0)
        #expect(await service.check(.memoryCritical) == 0)
        #expect(tabs[0].isLoaded)
    }

    @Test func `a memory warning suspends the oldest half without snapshots`() async {
        // Each tab is hidden when the next one opens.
        var tabs = openTabs(2)
        clock.advance(300)
        tabs.append(contentsOf: openTabs(1))
        clock.advance(300)
        tabs.append(contentsOf: openTabs(1))
        clock.advance(270)
        tabs.append(contentsOf: openTabs(1))
        clock.advance(30)

        // Hidden for 15, 10 and 5 min, and 30 s: the last one is spared, half (rounded) of the other three go.
        #expect(await service.check(.memoryWarning) == 2)
        #expect(tabs[0].suspension.isSuspended)
        #expect(tabs[1].suspension.isSuspended)
        #expect(tabs[2].isLoaded)
        #expect(tabs[3].isLoaded)
        #expect(tabs[4].isLoaded)
        #expect(fakes.snapshotRequests == 0)
    }

    @Test func `critical memory suspends every hidden tab and drops the snapshots`() async {
        let tabs = openTabs(3)
        clock.advance(31 * 60)
        #expect(await service.check(.inactivity) == 2)
        #expect(tabs[0].suspension.snapshot != nil)
        let late = manager.newTab()
        manager.select(tabs[2])
        service.refreshVisibility()

        #expect(await service.check(.memoryCritical) == 1)
        #expect(late.suspension.isSuspended)
        #expect(tabs[0].suspension.snapshot == nil)
        #expect(tabs[1].suspension.snapshot == nil)
        #expect(tabs[2].isLoaded)
    }

    /// A memory warning starts a check without waiting for the timer.
    @Test func `a memory alert runs a check right away`() async throws {
        let tabs = openTabs(2)
        service.schedule(.memoryCritical)
        try await waitUntil { tabs[0].suspension.isSuspended }
        #expect(tabs[1].isLoaded)
    }

    @Test func `a tab shown during its snapshot is not suspended`() async {
        let tabs = openTabs(2)
        clock.advance(31 * 60)
        fakes.duringSnapshot = { [manager] in manager.select(tabs[0]) }
        #expect(await service.check(.inactivity) == 0)
        #expect(tabs[0].isLoaded)
        #expect(!tabs[0].suspension.isSuspended)
    }

    /// Peek is not a placed tab: never suspended, and its originating tab is shown.
    @Test func `the Peek page and its source are never suspended`() async throws {
        let source = manager.insertTab(configuration: TestPages.configuration(), after: nil, select: true)
        source.load(TestPages.url("source"))
        try await waitUntil { source.title == "source" && !source.isLoading }
        let peek = try #require(manager.openPeek(TestPages.url("apercu"), from: source))
        clock.advance(24 * 3600)
        #expect(await service.check(.memoryCritical) == 0)
        #expect(source.isLoaded)
        #expect(peek.tab.isLoaded)
    }

    /// Task 5.8: as long as the sign-in window opened by a tab is still open, the tab keeps its page, otherwise
    /// `window.opener` would no longer find it.
    @Test func `a tab with an open sign-in window is never suspended`() async throws {
        session.popupManager.prepareForTests()
        let tabs = openTabs(2)
        let opener = tabs[0]
        let popupWebView = try #require(manager.coordinator.webView(
            opener.loadedWebView,
            createWebViewWith: opener.configuration,
            for: FakeNavigationAction(url: TestPages.url("connexion"), modifierFlags: []),
            windowFeatures: FakeWindowFeatures(width: 500, height: 600),
        ))
        let popup = try #require(session.popupManager.window(for: popupWebView))
        clock.advance(3600)

        #expect(await service.check(.memoryCritical) == 0)
        #expect(opener.isLoaded)

        popup.close()
        #expect(await service.check(.memoryCritical) == 1)
        #expect(opener.suspension.isSuspended)
    }

    /// A favorite is shared by the Spaces of the profile: a single tab, examined once.
    @Test func `a favorite shared by two Spaces is shown in the displayed one`() async {
        let favorite = openTabs(1)[0]
        manager.setPlace(favorite, to: .favorite)
        model.newSpace()
        manager.select(favorite)
        clock.advance(24 * 3600)
        #expect(await service.check(.memoryCritical) == 0)
        #expect(favorite.isLoaded)
    }

    /// A window of its own tabs (detached tab): its hidden tabs sleep like those of a Space.
    @Test func `hidden tabs of a window of its own tabs are suspended too`() async {
        let tab = openTabs(1)[0]
        let state = model.detachToNewWindow(tab)
        let window = WindowModels(session: session, spaceID: state.spaceID, windowTabsID: state.windowTabsID).window
        window.windowDidAppear()
        service.windowDidAppear(window)
        let hidden = window.tabManager.newTab()
        window.tabManager.select(tab)
        service.refreshVisibility()
        clock.advance(3600)
        #expect(await service.check(.inactivity) == 1)
        #expect(hidden.suspension.isSuspended)
        #expect(tab.isLoaded)
    }
}
