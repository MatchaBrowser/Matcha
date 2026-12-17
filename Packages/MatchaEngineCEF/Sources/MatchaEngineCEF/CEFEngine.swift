import AppKit
import CEFBridge
import Foundation
import MatchaCore
import OSLog

extension Logger {
    nonisolated static let cef = Logger(subsystem: "com.matchabrowser.matcha", category: "CEF")
}

/// Chromium through CEF (phase 15), when the user chose it (`EngineChoice`): started once by `start()` before the first
/// page, stopped when the app quits. Its data live in `Engines/CEF/Profiles` of the app's Application Support
/// (`EngineDataFolders`). Task 15.2 lays the engine down: pages load and report their address, title and loading;
/// the rest of the contract comes with tasks 15.3 to 15.7, and the capabilities say only what is done.
@MainActor
public final class CEFEngine: BrowserEngine {
    /// What CEF offers: pages, their PDF, the app's scripts in their own worlds and a blocker.
    public static let capabilities = BrowserEngineCapabilities(
        extensionSources: [],
        contentBlocking: .requestFilter,
        isolatedWorlds: true,
        webInspector: false,
        pdfExport: true,
        printing: false,
        protectedMedia: false,
    )

    public var capabilities: BrowserEngineCapabilities {
        Self.capabilities
    }

    private let folders: EngineDataFolders
    private lazy var engineProfile = CEFProfile.engineDefault(in: folders.profiles.appendingPathComponent("Default"))
    /// Profiles whose files Chromium has opened since the launch.
    private var openedProfiles: Set<UUID> = []
    private var terminationObserver: (any NSObjectProtocol)?

    private init(folders: EngineDataFolders) {
        self.folders = folders
    }

    /// Starts CEF and makes the engine; nil if CEF couldn't start (framework missing from the app, another process
    /// using its folder). The app's NSApplication must be `MatchaCEFApplication` (its Info.plist's principal class).
    public static func start() -> CEFEngine? {
        guard let support = AppDirectories.applicationSupport else {
            Logger.cef.error("No Application Support folder")
            return nil
        }
        // Its real path: CEF keeps in memory the data of a folder it reaches through a link.
        try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        let path = try? support.resourceValues(forKeys: [.canonicalPathKey]).canonicalPath
        let folders = EngineDataFolders(engine: "CEF", applicationSupport: path.map { URL(filePath: $0) } ?? support)
        try? FileManager.default.createDirectory(at: folders.profiles, withIntermediateDirectories: true)
        // CEF wants the app's own NSApplication before it starts.
        guard MatchaCEFApplication.shared is MatchaCEFApplication else {
            Logger.cef.error("The app's NSApplication is not MatchaCEFApplication")
            return nil
        }
        let languages = Locale.preferredLanguages
        guard MCEFRuntime.start(
            // CEF wants each profile's folder right under its own, and quietly keeps the others in memory.
            withRootCachePath: folders.profiles.path,
            locale: languages.first,
            languages: acceptedLanguages(languages),
        ) else {
            Logger.cef.error("CEF did not start")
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

    /// The first language with its region, then each one's name alone: no more than websites need (“fr-FR,fr,en”).
    static func acceptedLanguages(_ preferred: [String]) -> String {
        var languages: [String] = []
        for language in preferred.prefix(1) + preferred.map({ String($0.prefix { $0 != "-" }) }) where !languages.contains(language) {
            languages.append(language)
        }
        return languages.isEmpty ? "en-US,en" : languages.joined(separator: ",")
    }

    // MARK: Profiles

    public func makeProfile(id: UUID) -> any BrowserProfile {
        openedProfiles.insert(id)
        return CEFProfile.stored(in: folders.profile(id))
    }

    public func makeEphemeralProfile() -> any BrowserProfile {
        CEFProfile.inMemory()
    }

    public func defaultProfile() -> any BrowserProfile {
        engineProfile
    }

    public func storedProfileIDs() async -> [UUID] {
        folders.storedProfileIDs()
    }

    /// Chromium keeps the files of a profile opened since the launch: its data are erased now, its folder at the next
    /// launch (`BrowserSession.removeOrphanProfileData`), as the error says.
    public func removeStoredProfile(id: UUID) async throws {
        if openedProfiles.contains(id) {
            await CEFProfile.stored(in: folders.profile(id)).removeAllData()
            throw CocoaError(.fileWriteNoPermission)
        }
        try folders.removeProfile(id)
    }

    // MARK: Pages

    public func makeConfiguration(for profile: any BrowserProfile) -> any BrowserPageConfiguration {
        CEFPageConfiguration.forTab(profile: profile)
    }

    /// The first address of each page waits for `work` (the blocker's lists, at launch).
    public func waitBeforeFirstLoad(for work: @escaping @MainActor () async -> Void) {
        CEFPageConfiguration.beforeFirstLoad = work
    }

    /// The vault's filling turned on or off: every page, those already made included.
    public func setVaultFill(enabled: Bool) {
        CEFPageConfiguration.setVaultFill(enabled: enabled)
    }

    public func makeAppPage(
        content: any AppPageContent,
        installScripts: (any PageScriptInstalling) -> Void,
        events: any AppPageEvents,
    ) -> any BrowserPage {
        let configuration = CEFPageConfiguration(profile: CEFProfile.inMemory())
        installScripts(configuration.scripts)
        let page = CEFPage(configuration: configuration)
        let appPage = CEFAppPage(content: content, events: events)
        page.appPage = appPage
        page.view.resourceProvider = { address in MainActor.assumeIsolated { appPage.resource(for: address) } }
        return page
    }
}
