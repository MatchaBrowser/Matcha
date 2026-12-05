import CEFBridge
import Foundation
import MatchaCore

/// The decision of the page's events, when they give it at once.
@MainActor
private final class PendingDecision {
    var isWaiting = true
    var decision: PageNavigationDecision?
}

/// Navigations, windows, `window.close()`, failed loads and the page's end (task 15.4), from CEF to the page's events.
/// CEF asks for a navigation and wants the answer at once: the events usually decide at once; when they wait (a
/// download waiting for the user), the navigation is cancelled and done again once they allowed it.
extension CEFPage: MCEFBrowserEvents {
    nonisolated func browserShouldNavigate(_ request: MCEFNavigationRequest) -> Bool {
        MainActor.assumeIsolated {
            guard let url = URL(string: request.url) else {
                return true
            }
            let frame = PageFrame(request.frame)
            if let appPage {
                return appPage.shouldNavigate(to: url, isMainFrame: frame.isMainFrame, isLink: request.transition == .link)
            }
            let action = action(for: request, url: url, targetFrame: frame, sourceFrame: frame)
            guard decide(action, url: url, isMainFrame: frame.isMainFrame) else {
                return false
            }
            scriptSession.prepareSite(url, isMainFrame: frame.isMainFrame)
            if frame.isMainFrame {
                self.url = url
                notify(.url)
            }
            return true
        }
    }

    nonisolated func browserView(forWindow request: MCEFNavigationRequest) -> MCEFBrowserView? {
        MainActor.assumeIsolated {
            guard let url = URL(string: request.url) else {
                return nil
            }
            appPage?.open(url)
            guard let events else {
                return nil
            }
            // As WebKit does: the navigation first (a link with ⌘ becomes a tab), then the window.
            let action = action(for: request, url: url, targetFrame: nil, sourceFrame: PageFrame(request.frame))
            guard decide(action, url: url, isMainFrame: true) else {
                return nil
            }
            let features = PopupWindowFeatures(
                width: request.width > 0 ? request.width : nil,
                height: request.height > 0 ? request.height : nil,
            )
            // Its own scripts, and the first page made from it gets the browser CEF makes (`forNewTab` keeps it).
            let window = CEFPageConfiguration.forTab(profile: configuration.profile)
            window.makesWindow = true
            defer { window.makesWindow = false }
            let page = events.page(self, requestsWindowWith: window, for: action, features: features) as? CEFPage
            return page?.view
        }
    }

    nonisolated func browserRequestsClose() {
        MainActor.assumeIsolated {
            events?.pageDidRequestClose(self)
        }
    }

    nonisolated func browserLoadFailed(_ code: Int32, url: String, isMainFrame: Bool) {
        MainActor.assumeIsolated {
            guard isMainFrame else {
                return
            }
            let trust = refusedCertificate.flatMap { $0.url == url ? $0.trust : nil }
            refusedCertificate = nil
            let error = CEFNetError.error(code: Int(code), url: URL(string: url), serverTrust: trust)
            events?.page(self, didFailProvisionalNavigationWith: error)
        }
    }

    nonisolated func browserProcessTerminated() {
        MainActor.assumeIsolated {
            appPage?.processDidTerminate()
            events?.pageProcessDidTerminate(self)
        }
    }

    // MARK: Decisions

    private func action(
        for request: MCEFNavigationRequest,
        url: URL,
        targetFrame: PageFrame?,
        sourceFrame: PageFrame,
    ) -> PageNavigationAction {
        PageNavigationAction(
            url: url,
            kind: Self.kind(request.transition),
            modifiers: Self.modifiers(request.modifiers),
            // A click the user made (a script's has no button).
            mouseButtons: request.userGesture && request.transition == .link ? 1 : 0,
            targetFrame: targetFrame,
            sourceFrame: sourceFrame,
            shouldPerformDownload: false,
        )
    }

    /// True if the navigation goes ahead now. Answered later: done again then (main frame), or downloaded.
    private func decide(_ action: PageNavigationAction, url: URL, isMainFrame: Bool) -> Bool {
        guard let events else {
            return true
        }
        let pending = PendingDecision()
        let (view, scriptSession) = (view, scriptSession)
        events.page(self, decidePolicyFor: action) { decision in
            if pending.isWaiting {
                pending.decision = decision
                return
            }
            switch decision {
            case .allow where isMainFrame:
                scriptSession.prepareSite(url, isMainFrame: true)
                view.allowNavigationLater(url.absoluteString)
            case .download:
                view.startDownload(url.absoluteString)
            case .allow, .cancel:
                break
            }
        }
        pending.isWaiting = false
        switch pending.decision {
        case .allow:
            return true
        case .download:
            view.startDownload(url.absoluteString)
            return false
        case .cancel, nil:
            return false
        }
    }

    private static func kind(_ transition: MCEFTransition) -> NavigationKind {
        switch transition {
        case .link: .linkActivated
        case .form: .formSubmitted
        case .backForward: .backForward
        case .reload: .reload
        default: .other
        }
    }

    private static func modifiers(_ modifiers: MCEFModifiers) -> KeyModifiers {
        var keys: KeyModifiers = []
        if modifiers.contains(.shift) {
            keys.insert(.shift)
        }
        if modifiers.contains(.command) {
            keys.insert(.command)
        }
        if modifiers.contains(.option) {
            keys.insert(.option)
        }
        return keys
    }
}
