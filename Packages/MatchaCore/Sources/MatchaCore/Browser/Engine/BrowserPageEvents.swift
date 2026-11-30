import Foundation

/// What a page asks or reports, in the terms of every engine: its host's navigation delegate (`NavigationCoordinator`)
/// receives it; each engine's adapter translates its own delegates (WebKit: `WebKitPageBridge`). Every request comes
/// with the frame that makes it (WB1), never decided from the tab's address.
public protocol BrowserPageEvents: AnyObject {
    // MARK: Navigation

    /// `decide` must be called once, at once or later (a download waiting for the user).
    func page(
        _ page: any BrowserPage,
        decidePolicyFor action: PageNavigationAction,
        decide: @escaping @MainActor @Sendable (PageNavigationDecision) -> Void,
    )
    func page(
        _ page: any BrowserPage,
        decidePolicyFor response: PageNavigationResponse,
        decide: @escaping @MainActor @Sendable (PageNavigationDecision) -> Void,
    )
    /// A navigation or a response became `download`.
    func page(_ page: any BrowserPage, didStart download: any PageDownload)
    /// A new document is displayed.
    func pageDidCommit(_ page: any BrowserPage)
    /// The document finished loading.
    func pageDidFinish(_ page: any BrowserPage)
    /// The load failed before showing anything.
    func page(_ page: any BrowserPage, didFailProvisionalNavigationWith error: any Error)
    /// The load failed once the document was shown.
    func page(_ page: any BrowserPage, didFailNavigationWith error: any Error)

    // MARK: Windows

    /// `target=_blank` or `window.open`: the new page must be made with `configuration` as is, otherwise
    /// `window.opener` does not work; nil refuses the window.
    func page(
        _ page: any BrowserPage,
        requestsWindowWith configuration: any BrowserPageConfiguration,
        for action: PageNavigationAction,
        features: PopupWindowFeatures,
    ) -> (any BrowserPage)?
    /// The page called `window.close()`.
    func pageDidRequestClose(_ page: any BrowserPage)

    // MARK: Dialogs, files, logins

    /// `alert`, `confirm`, `prompt` of `frame`; nil: “Cancel”.
    func page(
        _ page: any BrowserPage,
        showDialog kind: PageDialog.Kind,
        message: String,
        from frame: PageFrame,
    ) async -> PageDialogAnswer?
    /// Files for an `<input type="file">` of `frame`; nil: none.
    func page(
        _ page: any BrowserPage,
        chooseFilesAllowingMultiple multiple: Bool,
        directories: Bool,
        from frame: PageFrame,
    ) async -> [URL]?
    /// A server asks for a user name and password, or presents its certificate.
    func page(
        _ page: any BrowserPage,
        respondTo challenge: URLAuthenticationChallenge,
    ) async -> (URLSession.AuthChallengeDisposition, URLCredential?)

    // MARK: Permissions, process

    /// Camera and microphone: `origin` is the main page's, `frame` the one whose script asks. `decide` once.
    func page(
        _ page: any BrowserPage,
        requestsMedia kinds: Set<SitePermissionKind>,
        origin: FrameOrigin,
        from frame: PageFrame,
        decide: @escaping @MainActor @Sendable (Bool) -> Void,
    )
    /// The page's process ended (crash, or stopped by the system).
    func pageProcessDidTerminate(_ page: any BrowserPage)
}
