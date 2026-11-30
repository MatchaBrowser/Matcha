import AppKit
import MatchaCore

/// Relays the Mac's app notifications under the app's own names (`AppLifecycle`), at once: the observers of
/// `willTerminate` run before the app quits. Made and started once by the app (`AppEnvironment`).
@MainActor
public final class AppLifecycleRelay {
    public init() {}

    private var observers: [any NSObjectProtocol] = []

    public func start() {
        guard observers.isEmpty else {
            return
        }
        let center = NotificationCenter.default
        let relays: [(Notification.Name, Notification.Name)] = [
            (NSApplication.willTerminateNotification, AppLifecycle.willTerminate),
            (NSApplication.didBecomeActiveNotification, AppLifecycle.didBecomeActive),
        ]
        observers = relays.map { system, app in
            center.addObserver(forName: system, object: nil, queue: nil) { _ in
                center.post(name: app, object: nil)
            }
        }
    }
}
