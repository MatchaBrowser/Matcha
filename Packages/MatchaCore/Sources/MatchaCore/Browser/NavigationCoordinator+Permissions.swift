import OSLog

/// Site permissions (task 5.2): camera and microphone. A decision remembered for the profile answers at once;
/// otherwise the request waits in the banner of the page that made it (tab, Peek or mini window), with no timeout
/// and no automatic answer. The key is the origin of the main page; the banner names the requesting frame if it is
/// from another site. Notifications go through the same banner (`+Notifications`); location (macOS 27): postponed,
/// `DECISIONS.md`.
public extension NavigationCoordinator {
    /// `origin` is that of the main page, `frame` the frame whose script makes the request.
    func page(
        _ page: any BrowserPage,
        requestsMedia kinds: Set<SitePermissionKind>,
        origin: FrameOrigin,
        from frame: PageFrame,
        decide: @escaping @MainActor @Sendable (Bool) -> Void,
    ) {
        requestPermission(
            kinds,
            origin: origin.siteOrigin,
            frameOrigin: frame.origin.siteOrigin,
            in: page,
            response: PermissionResponse { decide($0) },
        )
    }

    /// Answers from the remembered decisions of the profile of `page`, or puts the request in the banner of its tab.
    func requestPermission(
        _ kinds: Set<SitePermissionKind>,
        origin: SiteOrigin?,
        frameOrigin: SiteOrigin?,
        in webPage: any BrowserPage,
        response: PermissionResponse,
    ) {
        guard let tabHost, let page = tab(of: webPage) else {
            Logger.permissions.notice("Request denied: unknown page")
            response.send(false)
            return
        }
        let scope = tabHost.sitePermissions(for: page)
        let stored = origin.flatMap { scope?.decisions(for: $0) } ?? [:]
        let host = origin?.displayHost ?? "?"
        switch SitePermissionPolicy.evaluate(kinds, stored: stored) {
        case .grant:
            Logger.permissions.info("Request granted by a remembered decision (\(host, privacy: .private))")
            response.send(true)
        case .deny:
            Logger.permissions.info("Request denied by a remembered decision (\(host, privacy: .private))")
            response.send(false)
        case let .ask(asked):
            Logger.permissions.info("Request waiting in the banner (\(host, privacy: .private))")
            page.permissionPrompts.enqueue(SitePermissionRequest(
                origin: origin,
                frameName: frameOrigin.flatMap { $0 == origin ? nil : $0.displayName },
                requested: kinds,
                asked: asked,
                scope: scope,
                response: response,
            ))
        }
    }
}
