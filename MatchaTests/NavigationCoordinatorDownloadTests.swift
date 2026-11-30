import Foundation
@testable import Matcha
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import Testing
import WebKit

/// The coordinator and downloads (task 5.1): `download` links, attaching downloads to their window. Responses are
/// tested by `DownloadPolicyTests` (a `WKNavigationResponse` created by hand makes WebKit crash when it is
/// released) and end to end by `DownloadIntegrationTests`.
@MainActor
@Suite(.webKit)
struct NavigationCoordinatorDownloadTests {
    private let manager = TabManager(websiteDataStore: .nonPersistent())

    @Test func `download link becomes a download, even with command`() throws {
        let recorder = PolicyRecorder()
        let webView = manager.newTab().loadedWebView
        let url = try #require(URL(string: "https://example.com/fichier.zip"))
        let action = FakeNavigationAction(url: url, modifierFlags: .command, shouldPerformDownload: true)

        manager.coordinator.webView(webView, decidePolicyFor: action) { recorder.record($0) }

        #expect(recorder.policies == [.download])
        #expect(manager.tabs.count == 1)
    }

    @Test func `downloads go to the session's list`() {
        let downloads = DownloadManager()
        let manager = TabManager(websiteDataStore: .nonPersistent(), services: SessionServices(downloads: downloads))
        #expect(manager.coordinator.downloadManager === downloads)
        #expect(manager.downloadScope == .regular)
        #expect(TabManager(websiteDataStore: .nonPersistent()).coordinator.downloadManager == nil)
    }

    @Test func `private sessions have their own scope, for every Space`() {
        let first = BrowserSession.makePrivate()
        let second = BrowserSession.makePrivate()
        #expect(first.downloadScope != .regular)
        #expect(first.downloadScope != second.downloadScope)
        #expect(first.spaces.allSatisfy { $0.tabManager.downloadScope == first.downloadScope })
        #expect(first.addSpace(inProfileOf: nil).tabManager.downloadScope == first.downloadScope)
    }

    @Test func `regular sessions use the regular scope`() throws {
        let session = try BrowserSession(container: BrowserSchema.makeContainer(inMemory: true))
        #expect(session.downloadScope == .regular)
        #expect(session.spaces.allSatisfy { $0.tabManager.downloadScope == .regular })
        #expect(MiniWindowManager.forTests(session: session).downloadScope == .regular)
    }
}
