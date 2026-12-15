import Foundation
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import Observation

/// Updates of the app itself (task 8.4), as the menu and Settings see them: Sparkle (`SparkleUpdater`) in the versions
/// that have it, none in the others (Chromium version until its own feed exists, Mac App Store, whose updates come
/// from the store).
@MainActor
protocol AppUpdater: AnyObject, Observable {
    /// False while a check or an installation is under way.
    var canCheckForUpdates: Bool { get }
    /// Looks for a new version once a day, without being asked.
    var checksAutomatically: Bool { get set }
    /// The app is about to quit to install an update the user accepted.
    var isRelaunching: Bool { get }

    /// Matcha > Check for Updates…: shows the result, even when there is nothing new.
    func checkForUpdates()
}

/// Which builds update themselves. Pure type.
nonisolated enum AppUpdates {
    static let feedKey = "SUFeedURL"
    static let publicKeyKey = "SUPublicEDKey"

    /// Published builds only (`scripts/release.sh`, `scripts/package.sh`): a development build has build number 1, any
    /// published version would replace it. Without a feed or the key that checks the updates, Sparkle would show an
    /// error at launch. Never in the unit tests' host app.
    static func areAvailable(info: [String: Any], isUnitTestHost: Bool) -> Bool {
        !isUnitTestHost && [AboutVersion.releaseVersionKey, feedKey, publicKeyKey].allSatisfy { key in
            (info[key] as? String)?.isEmpty == false
        }
    }
}
