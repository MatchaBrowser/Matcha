import AppKit
import CEFBridge
import Foundation
import MatchaCore
import OSLog

/// Chromium through CEF (phase 15), for the Chromium version of the app: started once by `start()` before the first
/// page, stopped when the app quits. Its data live in `Engines/CEF` of the app's Application Support
/// (`EngineDataFolders`). Task 15.2 lays the engine down: pages load and report their address, title and loading;
/// the rest of the contract comes with tasks 15.3 to 15.7, and the capabilities say only what is done.
@MainActor
public final class CEFEngine: BrowserEngine {
    private static let logger = Logger(subsystem: "com.matchabrowser.matcha", category: "CEF")

    /// What CEF offers so far: pages and their PDF (isolated worlds: 15.5, blocker: 15.7).
    public static let capabilities = BrowserEngineCapabilities(
        extensionSources: [],
        contentBlocking: nil,
        isolatedWorlds: false,
        webInspector: false,
        pdfExport: true,
        printing: false,
        protectedMedia: false,
    )

    public var capabilities: BrowserEngineCapabilities {
        Self.capabilities
    }

    private let folders: EngineDataFolders
    private lazy var engineProfile = CEFProfile(isPersistent: true)
    private var terminationObserver: (any NSObjectProtocol)?

    private init(folders: EngineDataFolders) {
        self.folders = folders
    }

    /// Starts CEF and makes the engine; nil if CEF couldn't start (framework missing from the app, another process
    /// using its folder). The app's NSApplication must be `MatchaCEFApplication` (its Info.plist's principal class).
    public static func start() -> CEFEngine? {
        guard let folders = EngineDataFolders(engine: "CEF") else {
            logger.error("No Application Support folder")
            return nil
        }
        try? FileManager.default.createDirectory(at: folders.root, withIntermediateDirectories: true)
        // CEF wants the app's own NSApplication before it starts.
        guard MatchaCEFApplication.shared is MatchaCEFApplication else {
            logger.error("The app's NSApplication is not MatchaCEFApplication")
            return nil
        }
        guard MCEFRuntime.start(withRootCachePath: folders.root.path, locale: Locale.preferredLanguages.first) else {
            logger.error("CEF did not start")
            return nil
        }
        let engine = CEFEngine(folders: folders)
        engine.terminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main,
        ) { _ in
            MainActor.assumeIsolated { MCEFRuntime.shutdown() }
        }
        return engine
    }

    // MARK: Profiles (task 15.6: a request context per profile)

    public func makeProfile(id _: UUID) -> any BrowserProfile {
        engineProfile
    }

    public func makeEphemeralProfile() -> any BrowserProfile {
        engineProfile
    }

    public func defaultProfile() -> any BrowserProfile {
        engineProfile
    }

    public func storedProfileIDs() async -> [UUID] {
        folders.storedProfileIDs()
    }

    public func removeStoredProfile(id: UUID) async throws {
        try folders.removeProfile(id)
    }

    // MARK: Pages

    public func makeConfiguration(for profile: any BrowserProfile) -> any BrowserPageConfiguration {
        CEFPageConfiguration(profile: profile)
    }

    public func makeAppPage(
        content _: any AppPageContent,
        installScripts: (any PageScriptInstalling) -> Void,
        events _: any AppPageEvents,
    ) -> any BrowserPage {
        let configuration = CEFPageConfiguration(profile: CEFProfile(isPersistent: false))
        installScripts(configuration.scripts)
        return configuration.makePage()
    }
}
