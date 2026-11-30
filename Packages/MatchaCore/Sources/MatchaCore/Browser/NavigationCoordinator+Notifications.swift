import Foundation
import OSLog

/// Notifications of the pages (`PageNotificationScript`): the decision is the profile's, per origin, like the camera's
/// (`SitePermissionKind.notifications`), asked in the page's banner. Checked here too, whatever the scripts say (review
/// WB2): only the main frame of a website in a secure context (https, or http on this Mac) may ask, once at a time;
/// a frame of the same website may notify, never one of another site; nothing in a private window, where nothing is
/// remembered.
extension NavigationCoordinator: PageNotificationReceiving {
    /// Message of the notification script of `frame`; `reply` settles the script's promise.
    public func receive(
        _ message: PageNotificationMessage,
        from frame: PageFrame,
        in page: any ScriptablePage,
        reply: @escaping @MainActor @Sendable (Any?) -> Void,
    ) {
        guard let page = page as? any BrowserPage else {
            reply(nil)
            return
        }
        switch message {
        case .requestPermission:
            requestNotifications(from: frame, in: page) { reply($0.rawValue) }
        case let .show(content):
            showNotification(content, from: frame, in: page) { reply($0) }
        case let .close(scriptID):
            notificationCenter?.close(scriptID: scriptID, in: page)
            reply(nil)
        }
    }

    /// Before a navigation of the main frame to `destination`: the decision of its website, read by the script of the
    /// next documents (review WB10: only this one).
    public func prepareNotifications(for page: any BrowserPage, destination: URL?) {
        guard let notificationCenter else {
            return
        }
        let scope = notificationScope(for: page)
        let origin = SiteOrigin.web(of: destination)
        let permission = PageNotificationPermission(origin.flatMap { scope?.decision(.notifications, for: $0) })
        notificationCenter.prepare(page, isAvailable: scope != nil, origin: origin?.key, permission: permission)
    }

    /// The decision of `origin` changed in the settings while `page` shows it (`BrowserSession`, review IU16): its
    /// displayed document reads it at once (review WB10).
    public func notificationDecisionDidChange(_ decision: SitePermissionDecision?, origin: SiteOrigin, on page: BrowserTab) {
        guard let notificationCenter, let webPage = page.webPage, notificationScope(for: webPage) != nil else {
            return
        }
        notificationCenter.update(webPage, origin: origin.key, permission: PageNotificationPermission(decision))
    }

    /// New document: the page may notify, and is then never put to sleep (task 5.6), if its website is allowed.
    public func notificationsDocumentDidChange(in webPage: any BrowserPage, page: BrowserTab) {
        let origin = SiteOrigin.web(of: webPage.url)
        page.canSendNotifications = origin.map { notificationScope(for: webPage)?.decision(.notifications, for: $0) == .allow } ?? false
    }

    /// Decisions of the profile of `page`; nil without a notification center or in a private window.
    private func notificationScope(for page: any BrowserPage) -> SitePermissionScope? {
        guard notificationCenter != nil, let scope = sitePermissions(for: page), scope.store.isPersistent else {
            return nil
        }
        return scope
    }

    /// Website of `frame` if it may use notifications: that of the displayed document (never the one being loaded), in a
    /// secure context.
    private func notificationOrigin(of frame: PageFrame, in page: any BrowserPage) -> SiteOrigin? {
        guard let origin = frame.origin.siteOrigin, origin.isSecureContext,
              origin == SiteOrigin.web(of: displayedDocument(of: page))
        else {
            return nil
        }
        return origin
    }

    /// `Notification.requestPermission()`: the remembered decision, or the page's banner. Allowed: macOS asks once
    /// whether Matcha may show notifications.
    private func requestNotifications(
        from frame: PageFrame,
        in webPage: any BrowserPage,
        reply: @escaping @MainActor @Sendable (PageNotificationPermission) -> Void,
    ) {
        guard notificationScope(for: webPage) != nil, frame.isMainFrame, let origin = notificationOrigin(of: frame, in: webPage) else {
            Logger.notifications.notice("Notification request denied: private window, insecure page or frame")
            reply(.denied)
            return
        }
        if tab(of: webPage)?.permissionPrompts.isAsking([.notifications], origin: origin) == true {
            // Already in the banner: a page can't pile up the same request.
            reply(.default)
            return
        }
        let tab = tab(of: webPage)
        let response = PermissionResponse { [weak self, weak tab] granted in
            reply(granted ? .granted : .denied)
            guard granted, let self, let tab else {
                return
            }
            tab.canSendNotifications = true
            Task { await self.notificationCenter?.requestAuthorization() }
        }
        requestPermission([.notifications], origin: origin, frameOrigin: origin, in: webPage, response: response)
    }

    /// `new Notification(…)`: shown if the website is allowed; `reply` receives false otherwise (`error` event).
    private func showNotification(
        _ content: PageNotificationContent,
        from frame: PageFrame,
        in webPage: any BrowserPage,
        reply: @escaping @MainActor @Sendable (Bool) -> Void,
    ) {
        guard let notificationCenter, let scope = notificationScope(for: webPage),
              let origin = notificationOrigin(of: frame, in: webPage),
              scope.decision(.notifications, for: origin) == .allow,
              let page = tab(of: webPage)
        else {
            Logger.notifications.notice("Notification refused: website not allowed")
            reply(false)
            return
        }
        Task {
            let sender = PageNotificationCenter.Sender(page: page, webPage: webPage, frame: frame)
            await reply(notificationCenter.post(content, origin: origin, profileID: scope.profileID, from: sender))
        }
    }
}
