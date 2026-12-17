import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import SwiftUI

/// Matcha > Check for Updates…, under About Matcha, in the builds that update themselves.
struct UpdateCommands: Commands {
    let updater: (any AppUpdater)?

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            if let updater {
                Button { updater.checkForUpdates() } label: {
                    Text("Check for Updates…", comment: "Matcha menu: looks for a new version of the app")
                }
                .disabled(!updater.canCheckForUpdates)
            }
        }
    }
}
