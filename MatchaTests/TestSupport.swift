import Foundation
@testable import Matcha
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import Testing
import WebKit

extension BrowserTab {
    /// The tab's web view, created if needed.
    var loadedWebView: WKWebView {
        makeWebViewIfNeeded()
    }
}

extension TabManager {
    /// Placed tab that owns `webView`.
    func tab(for webView: WKWebView) -> BrowserTab? {
        (webView as? any BrowserPage).flatMap { tab(showing: $0) }
    }

    /// Placed tab, or Peek page, that owns `webView`.
    func tabOrPeek(for webView: WKWebView) -> BrowserTab? {
        (webView as? any BrowserPage).flatMap { tabOrPeek(showing: $0) }
    }
}

/// Serves local HTML pages under the `obtest:` scheme, to test navigation without network.
/// `obtest://pages/<name>` returns a page whose title is `<name>`; the `body` parameter
/// provides the HTML content of the body. A name ending in `.svg` returns an image (a blue square of 400 points).
@MainActor
final class TestPages: NSObject, WKURLSchemeHandler {
    static let scheme = "obtest"

    static func url(_ name: String, body: String = "") -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = "pages"
        components.path = "/\(name)"
        if !body.isEmpty {
            components.queryItems = [URLQueryItem(name: "body", value: body)]
        }
        return required(components.url, else: URL(filePath: "/invalid-test-address"))
    }

    /// The app's configuration, with the `obtest:` scheme added.
    static func configuration() -> WKWebViewConfiguration {
        let configuration = WebConfigurationFactory().makeConfiguration(websiteDataStore: .nonPersistent())
        configuration.setURLSchemeHandler(TestPages(), forURLScheme: scheme)
        return configuration
    }

    func webView(_: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else { return }
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let title = url.lastPathComponent
        let body = components?.queryItems?.first { $0.name == "body" }?.value ?? ""
        let isImage = url.pathExtension == "svg"
        let content = isImage
            ? "<svg xmlns='http://www.w3.org/2000/svg' width='400' height='400'><rect width='400' height='400' fill='blue'/></svg>"
            : "<!doctype html><html><head><title>\(title)</title></head><body>\(body)</body></html>"
        let mimeType = isImage ? "image/svg+xml" : "text/html"
        let response = URLResponse(url: url, mimeType: mimeType, expectedContentLength: -1, textEncodingName: "utf-8")
        urlSchemeTask.didReceive(response)
        urlSchemeTask.didReceive(Data(content.utf8))
        urlSchemeTask.didFinish()
    }

    func webView(_: WKWebView, stop _: any WKURLSchemeTask) {}
}

/// Pages that never answer: their load stays pending (a site that doesn't respond, audit W4).
@MainActor
final class SilentPages: NSObject, WKURLSchemeHandler {
    static let scheme = "obtest-lent"

    func webView(_: WKWebView, start _: any WKURLSchemeTask) {}

    func webView(_: WKWebView, stop _: any WKURLSchemeTask) {}
}
