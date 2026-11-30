import Foundation
import OSLog
import UserNotifications

/// A notification as macOS shows it. Pure type.
public nonisolated struct SystemNotification: Equatable, Sendable {
    /// A new notification with the same identifier replaces the previous one.
    public let identifier: String
    public let title: String
    /// The website, as Safari shows it.
    public let subtitle: String
    public let body: String
    /// Groups the notifications of a website in the notification center.
    public let threadIdentifier: String
    public let isSilent: Bool

    public init(
        identifier: String,
        title: String,
        subtitle: String,
        body: String,
        threadIdentifier: String,
        isSilent: Bool,
    ) {
        self.identifier = identifier
        self.title = title
        self.subtitle = subtitle
        self.body = body
        self.threadIdentifier = threadIdentifier
        self.isSilent = isSilent
    }
}

/// Notifications of macOS (`UserNotificationsBridge`); a fake in the tests.
@MainActor
public protocol SystemNotifications: AnyObject {
    /// Receives the identifier of a notification the user clicked.
    var onActivate: (@MainActor (String) -> Void)? { get set }
    /// Asks macOS once whether Matcha may show notifications; true if it may.
    func requestAuthorization() async -> Bool
    func add(_ notification: SystemNotification) async throws
    func removeDelivered(_ identifiers: [String])
}

/// `UNUserNotificationCenter`: shows the notifications, even while Matcha is in front (as Safari does), and reports
/// clicks. Made once at launch (`AppEnvironment`), before a click that launches the app is delivered.
@MainActor
public final class UserNotificationsBridge: NSObject, SystemNotifications {
    public var onActivate: (@MainActor (String) -> Void)?
    private let center = UNUserNotificationCenter.current()

    override public init() {
        super.init()
        center.delegate = self
    }

    public func requestAuthorization() async -> Bool {
        switch await center.notificationSettings().authorizationStatus {
        case .authorized, .provisional:
            return true
        case .notDetermined:
            do {
                return try await center.requestAuthorization(options: [.alert, .sound])
            } catch {
                Logger.notifications.error("Authorization not requested: \(error.logSummary, privacy: .public)")
                return false
            }
        default:
            return false
        }
    }

    public func add(_ notification: SystemNotification) async throws {
        let content = UNMutableNotificationContent()
        content.title = notification.title
        content.subtitle = notification.subtitle
        content.body = notification.body
        content.threadIdentifier = notification.threadIdentifier
        content.sound = notification.isSilent ? nil : .default
        try await center.add(UNNotificationRequest(identifier: notification.identifier, content: content, trigger: nil))
    }

    public func removeDelivered(_ identifiers: [String]) {
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    private func activate(_ identifier: String) {
        onActivate?(identifier)
    }
}

extension UserNotificationsBridge: UNUserNotificationCenterDelegate {
    public nonisolated func userNotificationCenter(
        _: UNUserNotificationCenter,
        willPresent _: UNNotification,
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    public nonisolated func userNotificationCenter(_: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier else {
            return
        }
        let identifier = response.notification.request.identifier
        await activate(identifier)
    }
}
