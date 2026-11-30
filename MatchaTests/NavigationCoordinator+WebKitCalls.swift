import Foundation
@testable import Matcha
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import WebKit

/// WebKit's delegate calls, made as the page's bridge makes them (`WebKitPageBridge`): the tests speak to the
/// coordinator as WebKit does.
extension NavigationCoordinator {
    private var bridge: WebKitPageBridge {
        WebKitPageBridge(events: self)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void,
    ) {
        bridge.webView(webView, decidePolicyFor: navigationAction, decisionHandler: decisionHandler)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationResponsePolicy) -> Void,
    ) {
        bridge.webView(webView, decidePolicyFor: navigationResponse, decisionHandler: decisionHandler)
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures,
    ) -> WKWebView? {
        bridge.webView(webView, createWebViewWith: configuration, for: navigationAction, windowFeatures: windowFeatures)
    }

    func webViewDidClose(_ webView: WKWebView) {
        bridge.webViewDidClose(webView)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        bridge.webViewWebContentProcessDidTerminate(webView)
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        bridge.webView(webView, didCommit: navigation)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        bridge.webView(webView, didFinish: navigation)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        bridge.webView(webView, didFailProvisionalNavigation: navigation, withError: error)
    }

    func webView(
        _ webView: WKWebView,
        respondTo challenge: URLAuthenticationChallenge,
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?) {
        await bridge.webView(webView, respondTo: challenge)
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async {
        await bridge.webView(webView, runJavaScriptAlertPanelWithMessage: message, initiatedByFrame: frame)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
    ) async -> Bool {
        await bridge.webView(webView, runJavaScriptConfirmPanelWithMessage: message, initiatedByFrame: frame)
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
    ) async -> String? {
        await bridge.webView(webView, runJavaScriptTextInputPanelWithPrompt: prompt, defaultText: defaultText, initiatedByFrame: frame)
    }

    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
    ) async -> [URL]? {
        await bridge.webView(webView, runOpenPanelWith: parameters, initiatedByFrame: frame)
    }

    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void,
    ) {
        bridge.webView(
            webView,
            requestMediaCapturePermissionFor: origin,
            initiatedByFrame: frame,
            type: type,
            decisionHandler: decisionHandler,
        )
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        bridge.webView(webView, navigationAction: navigationAction, didBecome: download)
    }
}

extension WKWebView {
    /// Who receives what this page asks or reports (its bridge's events); nil for a web view of no page.
    var pageEvents: AnyObject? {
        (self as? BrowserWebView)?.pageBridge.events
    }
}
