import MatchaCore
import MatchaMac
import WebKit

public extension PageNavigationAction {
    init(_ action: WKNavigationAction) {
        self.init(
            url: action.request.url,
            kind: NavigationKind(action.navigationType),
            modifiers: action.keyModifiers,
            mouseButtons: action.mouseButtons,
            targetFrame: action.targetFrame.map(PageFrame.init),
            // Declared non-null, yet WebKit returns nil when it knows no source frame (review WB1).
            sourceFrame: (action.sourceFrame as WKFrameInfo?).map(PageFrame.init),
            shouldPerformDownload: action.shouldPerformDownload,
        )
    }
}

public extension PageNavigationResponse {
    init(_ response: WKNavigationResponse) {
        self.init(response: response.response, canShowMIMEType: response.canShowMIMEType, isForMainFrame: response.isForMainFrame)
    }
}
