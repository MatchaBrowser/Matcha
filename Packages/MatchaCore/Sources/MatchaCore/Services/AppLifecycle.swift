import Foundation

/// Moments of the app's life the services follow, posted to `NotificationCenter.default` under the app's own names: each
/// platform relays its system's (`AppLifecycleRelay` on the Mac), started by the app.
///
/// Not the same meaning everywhere: on the Mac, `willTerminate` comes before every normal quit. iOS sends it rarely: an
/// app in the background is killed without notice, so what must survive is saved before (to decide with the iOS app).
public nonisolated enum AppLifecycle {
    /// The app is about to quit.
    public static let willTerminate = Notification.Name("MatchaAppWillTerminate")
    /// The app has come to the front.
    public static let didBecomeActive = Notification.Name("MatchaAppDidBecomeActive")
}
