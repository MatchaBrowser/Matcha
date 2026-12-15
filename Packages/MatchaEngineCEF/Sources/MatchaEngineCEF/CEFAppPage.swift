import CEFBridge
import Foundation
import MatchaCore

/// What a page of the app's own (the notes editor) shows and asks, instead of a tab's events.
@MainActor
final class CEFAppPage {
    private let content: any AppPageContent
    private weak var events: (any AppPageEvents)?

    init(content: any AppPageContent, events: any AppPageEvents) {
        self.content = content
        self.events = events
    }

    func resource(for address: String) -> MCEFResource? {
        guard let url = URL(string: address), let resource = content.resource(for: url) else {
            return nil
        }
        return MCEFResource(data: resource.data, headers: resource.headers)
    }

    /// Its page is the only navigation of its main frame; an activated link goes to the app.
    func shouldNavigate(to url: URL, isMainFrame: Bool, isLink: Bool) -> Bool {
        // CEF's own first document, before the page.
        if isMainFrame, content.isPage(url) || url.absoluteString == "about:blank" {
            return true
        }
        if isLink {
            open(url)
        }
        return false
    }

    func open(_ url: URL) {
        events?.appPage(wantsToOpen: url)
    }

    func processDidTerminate() {
        events?.appPageProcessDidTerminate()
    }
}
