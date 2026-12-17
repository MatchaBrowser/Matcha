import AppKit
import MatchaCore
import OSLog

/// Quits Matcha and opens it again, for a setting read at launch (`EngineChoice`).
@MainActor
final class AppRelaunch {
    /// The user asked for it: the alert before quitting has nothing left to ask.
    private(set) var isRelaunching = false

    /// Waits for process $1 to end, then opens the app at $2: two copies of Matcha can't share Chromium's folder.
    private static let script = #"while /bin/kill -0 "$1" 2>/dev/null; do /bin/sleep 0.2; done; exec /usr/bin/open "$2""#

    func relaunch() {
        let process = Process()
        process.executableURL = URL(filePath: "/bin/sh")
        process.arguments = ["-c", Self.script, "sh", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath]
        do {
            try process.run()
        } catch {
            Logger.app.error("Relaunch failed: \(error.logSummary, privacy: .public)")
            return
        }
        isRelaunching = true
        NSApp.terminate(nil)
    }
}
