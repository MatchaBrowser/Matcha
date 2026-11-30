import Foundation
import MatchaCore
import MatchaMac
import OSLog
import WebKit

/// Serves the files of a page of the app's own (`AppPageContent`) under its scheme. Any other address fails.
public final class AppPageSchemeHandler: NSObject, WKURLSchemeHandler {
    private let content: any AppPageContent

    public init(content: any AppPageContent) {
        self.content = content
    }

    public func webView(_: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url,
              let resource = content.resource(for: url),
              let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: resource.headers)
        else {
            Logger.browser.error("App page file not served")
            urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        urlSchemeTask.didReceive(response)
        urlSchemeTask.didReceive(resource.data)
        urlSchemeTask.didFinish()
    }

    public func webView(_: WKWebView, stop _: any WKURLSchemeTask) {}
}
