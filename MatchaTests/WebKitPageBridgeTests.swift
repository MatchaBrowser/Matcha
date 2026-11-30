import Foundation
@testable import Matcha
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import Testing
import WebKit

/// WebKit's side of the page events (task 14.4): each page keeps its own bridge, which hands WebKit's delegates to the
/// page's events; without events, WebKit's defaults.
@MainActor
@Suite(.webKit)
struct WebKitPageBridgeTests {
    private let webView = BrowserWebView(frame: .zero, configuration: TestPages.configuration())

    @Test func `a page attached to its events is driven by its bridge`() {
        let coordinator = NavigationCoordinator()
        webView.attach(coordinator)
        #expect(webView.navigationDelegate === webView.pageBridge)
        #expect(webView.uiDelegate === webView.pageBridge)
        #expect(webView.pageBridge.events === coordinator)
        #expect(webView.pageMenuDelegate === coordinator)

        webView.attach(nil)
        #expect(webView.navigationDelegate == nil)
        #expect(webView.uiDelegate == nil)
        #expect(webView.pageBridge.events == nil)
        #expect(webView.pageMenuDelegate == nil)
    }

    @Test func `without events, WebKit keeps its defaults`() {
        let bridge = WebKitPageBridge()
        var policies: [WKNavigationActionPolicy] = []
        let action = FakeNavigationAction(url: TestPages.url("un"), modifierFlags: .command)
        bridge.webView(webView, decidePolicyFor: action) { policies.append($0) }
        #expect(policies == [.allow])
        #expect(bridge.webView(
            webView,
            createWebViewWith: TestPages.configuration(),
            for: action,
            windowFeatures: FakeWindowFeatures(width: 500, height: 600),
        ) == nil)
        var decisions: [WKPermissionDecision] = []
        bridge.webView(
            webView,
            requestMediaCapturePermissionFor: unsafeBitCast(WKSecurityOrigin?.none, to: WKSecurityOrigin.self),
            initiatedByFrame: unsafeBitCast(WKFrameInfo?.none, to: WKFrameInfo.self),
            type: .camera,
        ) { decisions.append($0) }
        #expect(decisions == [.deny])
    }
}
