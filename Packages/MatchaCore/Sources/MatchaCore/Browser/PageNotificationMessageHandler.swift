import OSLog

/// Receives the messages of the notification script, from its isolated world only (`PageNotificationScript.world`),
/// and hands them to the recipient that the page holds (`PageScriptRecipients.notifications`: its navigation
/// delegate, `NavigationCoordinator+Notifications`), which answers. A malformed message, or one from a page without a
/// recipient, gets a refusal.
public final class PageNotificationMessageHandler: PageScriptReplyingHandler {
    public func receive(_ message: PageScriptMessage, reply: PageScriptReply) {
        guard let parsed = PageNotificationMessage(body: message.body) else {
            Logger.notifications.notice("Malformed notification script message: refused")
            reply.refuse("Malformed message")
            return
        }
        guard let page = message.page, let recipient = page.scriptRecipients.notifications else {
            reply.refuse("No page")
            return
        }
        recipient.receive(parsed, from: message.frame, in: page) { reply($0) }
    }
}

/// Recipient of a page's notification messages (`PageNotificationMessageHandler`), held weakly by its page.
public protocol PageNotificationReceiving: AnyObject {
    func receive(
        _ message: PageNotificationMessage,
        from frame: PageFrame,
        in page: any ScriptablePage,
        reply: @escaping @MainActor @Sendable (Any?) -> Void,
    )
}
