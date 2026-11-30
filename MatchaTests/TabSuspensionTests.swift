import AppKit
import Foundation
@testable import Matcha
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import SwiftData
import Testing
import WebKit

/// Suspension of a tab (task 5.6) with real web views: the view is released, the tab keeps its page, its title and its
/// history, and is recreated at the same page.
@MainActor
@Suite(.webKit)
struct TabSuspensionTests {
    private let manager = TabManager(websiteDataStore: .nonPersistent())

    /// Tab that went through the local pages “un” then “deux” (back available), then hidden behind another one.
    private func hiddenTabWithHistory() async throws -> BrowserTab {
        let tab = manager.insertTab(configuration: TestPages.configuration(), after: nil, select: true)
        tab.load(TestPages.url("un"))
        try await waitUntil { tab.title == "un" && !tab.isLoading }
        tab.load(TestPages.url("deux"))
        try await waitUntil { tab.title == "deux" && tab.canGoBack && !tab.isLoading }
        manager.newTab()
        return tab
    }

    /// Small JPEG snapshot of the page `url`.
    private func snapshot(of url: URL?) throws -> TabSnapshot {
        let image = try #require(NSImage(size: NSSize(width: 4, height: 3), flipped: false) { rect in
            NSColor.red.setFill()
            rect.fill()
            return true
        }.cgImage(forProposedRect: nil, context: nil, hints: nil))
        return try TabSnapshot(data: #require(TabSnapshot.jpegData(from: image)), url: url, pageWidth: 800)
    }

    @Test func `suspending frees the web view and keeps the page as shown in the sidebar`() async throws {
        let tab = try await hiddenTabWithHistory()
        let url = tab.url
        let image = try #require(NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
            NSColor.red.setFill()
            rect.fill()
            return true
        }.cgImage(forProposedRect: nil, context: nil, hints: nil))
        let favicon = Favicon(image: image, tone: .neutral)
        tab.favicon = favicon
        tab.suspend(snapshot: nil)

        #expect(tab.webView == nil)
        #expect(!tab.isLoaded)
        #expect(tab.appearsLoaded)
        #expect(tab.suspension.isSuspended)
        #expect(tab.url == url)
        #expect(tab.title == "deux")
        #expect(tab.displayTitle == "deux")
        #expect(tab.favicon === favicon)
        #expect(tab.savedInteractionState != nil)
        // Still placed: the sidebar and the command bar show it.
        #expect(manager.tabs.contains { $0 === tab })
    }

    @Test func `a suspended tab comes back on its page with its history`() async throws {
        let tab = try await hiddenTabWithHistory()
        tab.suspend(snapshot: nil)

        manager.select(tab)
        #expect(tab.isLoaded)
        #expect(!tab.suspension.isSuspended)
        // During the reload, the sidebar keeps the title and the address.
        #expect(tab.title == "deux")
        #expect(tab.url == TestPages.url("deux"))
        try await waitUntil { tab.webView?.title == "deux" && tab.canGoBack && !tab.isLoading }
        #expect(tab.title == "deux")

        tab.goBack()
        try await waitUntil { tab.title == "un" && tab.canGoForward }
    }

    /// A suspended pinned tab keeps the page it was on, not its original address (as in Arc).
    @Test func `a pinned tab keeps its current page, not its pinned address`() async throws {
        let tab = manager.insertTab(configuration: TestPages.configuration(), after: nil, select: true)
        tab.load(TestPages.url("origine"))
        try await waitUntil { tab.title == "origine" && !tab.isLoading }
        manager.setPlace(tab, to: .pinned)
        tab.load(TestPages.url("ailleurs"))
        try await waitUntil { tab.title == "ailleurs" && tab.canGoBack && !tab.isLoading }
        manager.newTab()

        tab.suspend(snapshot: nil)
        #expect(tab.pinnedURL == TestPages.url("origine"))
        manager.select(tab)
        try await waitUntil { tab.webView?.title == "ailleurs" && tab.canGoBack && !tab.isLoading }
        #expect(tab.url == TestPages.url("ailleurs"))
        #expect(tab.pinnedURL == TestPages.url("origine"))

        // Closing still takes it back to its origin, without history.
        manager.close(tab)
        #expect(!tab.suspension.isSuspended)
        #expect(tab.url == TestPages.url("origine"))
        #expect(tab.savedInteractionState == nil)
    }

    @Test func `the snapshot covers the same page until it has loaded`() async throws {
        let tab = try await hiddenTabWithHistory()
        try tab.suspend(snapshot: snapshot(of: tab.url))
        #expect(tab.suspension.snapshot != nil)
        #expect(tab.suspension.cover == nil)

        manager.select(tab)
        #expect(tab.suspension.cover != nil)
        #expect(tab.suspension.snapshot == nil)
        try await waitUntil { tab.suspension.cover == nil }
        #expect(!tab.suspension.isRestoring)
        // Under the load of the whole suite, the title can come just after the end of the reload.
        try await waitUntil { tab.title == "deux" }
    }

    @Test func `a snapshot of another page never covers the tab`() async throws {
        let tab = try await hiddenTabWithHistory()
        try tab.suspend(snapshot: snapshot(of: TestPages.url("autre")))
        manager.select(tab)
        #expect(tab.suspension.cover == nil)
    }

    @Test func `loading another address drops the snapshot`() async throws {
        let tab = try await hiddenTabWithHistory()
        try tab.suspend(snapshot: snapshot(of: tab.url))
        manager.select(tab)
        #expect(tab.suspension.cover != nil)
        tab.load(TestPages.url("trois"))
        #expect(tab.suspension.cover == nil)
        try await waitUntil { tab.title == "trois" && !tab.isLoading }
    }

    @Test func `unloading or closing forgets the suspension`() async throws {
        let tab = try await hiddenTabWithHistory()
        try tab.suspend(snapshot: snapshot(of: tab.url))
        tab.unload(resettingTo: nil, title: nil)
        #expect(!tab.suspension.isSuspended)
        #expect(tab.suspension.snapshot == nil)
        #expect(!tab.appearsLoaded)
    }

    @Test func `duplicating a suspended tab keeps its history`() async throws {
        let tab = try await hiddenTabWithHistory()
        tab.suspend(snapshot: nil)
        let copy = manager.duplicate(tab)
        try await waitUntil { copy.title == "deux" && copy.canGoBack && !copy.isLoading }
        #expect(tab.suspension.isSuspended)
    }

    /// Reloading a page woken from suspension is not a new visit (task 5.5); a local page comes back with its
    /// history.
    @Test func `a local page comes back without a new visit`() async throws {
        let pages = LocalTestPages()
        let container = try BrowserSchema.makeContainer(inMemory: true)
        manager.history = HistoryScope(store: HistoryStore(container: container), profileID: UUID(), spaceID: UUID())
        func visits() -> Int {
            (try? container.mainContext.fetchCount(FetchDescriptor<HistoryRecord>())) ?? -1
        }
        let tab = manager.newTab(url: pages.index)
        try await waitUntil { tab.title == LocalTestPages.indexTitle && !tab.isLoading && visits() == 1 }
        tab.load(pages.second)
        try await waitUntil { tab.title == LocalTestPages.secondTitle && !tab.isLoading && visits() == 2 }
        manager.newTab()

        tab.suspend(snapshot: nil)
        let finished = tab.history.finishedLoads
        manager.select(tab)
        try await waitUntil {
            tab.webView?.title == LocalTestPages.secondTitle && !tab.suspension.isRestoring && tab.history.finishedLoads > finished
        }
        #expect(visits() == 2)

        tab.goBack()
        try await waitUntil { tab.title == LocalTestPages.indexTitle && !tab.isLoading }
        // A page you come back to is a visit, as before the suspension.
        try await waitUntil { visits() == 3 }
    }
}
