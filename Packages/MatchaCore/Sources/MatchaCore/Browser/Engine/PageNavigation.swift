import Foundation

/// A navigation a page is about to start, in the terms of every engine (`BrowserPageEvents`).
public struct PageNavigationAction {
    public let url: URL?
    public let kind: NavigationKind
    public let modifiers: KeyModifiers
    /// Mouse buttons, as a mask: 1 left (and Return on a link), 2 right, 4 middle, 0 none (click simulated by the page).
    public let mouseButtons: Int
    /// The frame to navigate; nil for a new window.
    public let targetFrame: PageFrame?
    /// The frame whose document asks (WB1); nil for a load started by the app.
    public let sourceFrame: PageFrame?
    /// The page asked for a download (`download` attribute of a link).
    public let shouldPerformDownload: Bool

    public init(
        url: URL? = nil,
        kind: NavigationKind,
        modifiers: KeyModifiers,
        mouseButtons: Int,
        targetFrame: PageFrame? = nil,
        sourceFrame: PageFrame? = nil,
        shouldPerformDownload: Bool,
    ) {
        self.url = url
        self.kind = kind
        self.modifiers = modifiers
        self.mouseButtons = mouseButtons
        self.targetFrame = targetFrame
        self.sourceFrame = sourceFrame
        self.shouldPerformDownload = shouldPerformDownload
    }
}

/// A response the page received for a navigation, before showing it.
public struct PageNavigationResponse {
    public let response: URLResponse
    /// The engine can show this kind of content.
    public let canShowMIMEType: Bool
    public let isForMainFrame: Bool

    public init(
        response: URLResponse,
        canShowMIMEType: Bool,
        isForMainFrame: Bool,
    ) {
        self.response = response
        self.canShowMIMEType = canShowMIMEType
        self.isForMainFrame = isForMainFrame
    }
}

/// What becomes of a navigation or a response.
public nonisolated enum PageNavigationDecision: Sendable {
    case allow
    case cancel
    /// Turned into a download (`BrowserPageEvents.page(_:didStart:)` follows).
    case download
}
