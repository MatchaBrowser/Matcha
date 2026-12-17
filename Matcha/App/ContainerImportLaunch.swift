import AppKit
import MatchaCore
import OSLog

/// At launch, before anything is read: the data of the versions of Matcha that ran in the sandbox (`ContainerImport`).
@MainActor
enum ContainerImportLaunch {
    /// False if the user chose to quit: nothing was opened. Never in the tests (store in memory or of their own).
    static func run(defaults: UserDefaults = .standard) -> Bool {
        guard !TestEnvironment.usesInMemoryStore(),
              TestEnvironment.arguments(defaults)?.string(forKey: BrowserSession.storeNameKey) == nil,
              let importer = ContainerImport(), importer.isNeeded
        else {
            return true
        }
        while true {
            do {
                // Its store can't be copied while another copy of Matcha writes in it.
                guard !isRunningElsewhere else {
                    throw CocoaError(.fileLocking)
                }
                let settings = try importer.run()
                settings.forEach { defaults.set($0.value, forKey: $0.key) }
                // The sign-ins just brought are WebKit's.
                defaults.set(EngineChoice.webKit.rawValue, forKey: EngineChoice.key)
                Logger.app.notice("Data brought from the sandbox")
                return true
            } catch {
                Logger.app.error("Data not brought from the sandbox: \(error.logSummary, privacy: .public)")
                if !asksToTryAgain(error) {
                    return false
                }
            }
        }
    }

    private static var isRunningElsewhere: Bool {
        guard let identifier = Bundle.main.bundleIdentifier else {
            return false
        }
        let own = ProcessInfo.processInfo.processIdentifier
        return NSRunningApplication.runningApplications(withBundleIdentifier: identifier).contains { $0.processIdentifier != own }
    }

    /// Starting with empty data is not offered: the import would never be tried again.
    private static func asksToTryAgain(_ error: any Error) -> Bool {
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = String(
            localized: "Matcha can't bring over your data.",
            comment: "Alert at the first launch of the version that keeps its data in another folder",
        )
        alert.informativeText = String(
            localized: """
            This version keeps your tabs, settings and website data in a new place, and copying them failed \
            (\(error.logSummary)). Nothing is lost: the originals are untouched. Quit any other open copy of Matcha, \
            check that your disk has free space, then try again.
            """,
            comment: "Alert at the first launch of the version that keeps its data in another folder; %@ is the error code",
        )
        alert.addButton(withTitle: String(localized: "Try Again", comment: "Button of the alert shown when copying the data failed"))
        alert.addButton(withTitle: String(localized: "Quit", comment: "Button of the alert shown when the data can't be read"))
        NSApp.activate()
        return alert.runModal() == .alertFirstButtonReturn
    }
}
