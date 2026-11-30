import MatchaCore
import MatchaMac
import WebKit

public extension WebConfigurationFactory {
    func makeAppPage(
        content: any AppPageContent,
        installScripts: (any PageScriptInstalling) -> Void,
        events: any AppPageEvents,
    ) -> any BrowserPage {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.setURLSchemeHandler(AppPageSchemeHandler(content: content), forURLScheme: content.scheme)
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.preferences.isElementFullscreenEnabled = false
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        installScripts(configuration.userContentController)
        let webView = BrowserWebView(frame: .zero, configuration: configuration)
        let delegate = AppPageDelegate(content: content, events: events)
        webView.navigationDelegate = delegate
        webView.uiDelegate = delegate
        webView.ownDelegate = delegate
        webView.allowsBackForwardNavigationGestures = false
        webView.allowsLinkPreview = false
        #if DEBUG
            webView.isInspectable = true
        #endif
        return webView
    }
}
