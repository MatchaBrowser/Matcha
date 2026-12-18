import Foundation
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import WebKit
#if !APP_STORE
    import MatchaEngineCEF
#endif

/// The app's composition root (audit C2): the shared services, made once in `MatchaApp.init` and handed to whoever
/// needs them (initializers, `.environment`), never reached through a `static let shared`.
@MainActor
final class AppEnvironment {
    /// Icons of the websites, cached on disk.
    let favicons = FaviconService(directory: FaviconService.defaultDirectory)
    let downloads = DownloadManager()
    /// The blocker: with an engine that filters requests (Chromium); set aside with WebKit (task 6.2).
    let contentBlocker: ContentBlockerService?
    let extensions: ExtensionManager
    /// Configuration of every page: source viewer and extensions.
    let pages: WebConfigurationFactory
    /// The engine of the pages (`EngineChoice`): WebKit, through its configurations (`pages`) and data stores, or Chromium
    /// through CEF, loaded only then; WebKit if it couldn't start (logged).
    let engine: any BrowserEngine
    /// Which one it is.
    let runningEngine: EngineChoice
    /// The relaunch that changes it.
    let relaunch = AppRelaunch()

    /// Dialogs and panels of the pages.
    let pageDialogs = SystemPageDialogs()

    /// The windows as extensions see them, and the pages opened for them.
    let extensionWindows: ExtensionWindows
    /// Sync of the extensions installed from a file.
    let extensionSync: ExtensionSyncAdapter
    /// Sync through a private server (tasks 7.7 and 7.9).
    let sync: SyncService
    /// Today tabs of the account's other Macs, filled by sync (`SYNC.md` § 2.4).
    let otherMacs = OtherMacsTabs()
    /// The vault of the signed-in account (`VAULT.md`), and what locks it.
    let vault = VaultService(defaults: .standard)
    let vaultLockEvents = VaultLockEvents()
    /// Where the vault copies its secrets: concealed, cleared after 90 seconds and at the lock (`VAULT.md` § 7.5).
    let vaultClipboard = VaultClipboard.system
    let vaultWindow = VaultWindowState()
    /// Tab shown by the Settings window.
    let settingsSelection = SettingsSelection()
    /// Shortcuts of the menu commands, and their recording (Settings > Shortcuts).
    let menuShortcuts = MenuShortcutStore(defaults: .standard)
    let shortcutRecorder = ShortcutRecorder()
    /// Edit > Find on the pages of the active window.
    let pageFind = PageFindResponder()
    /// Notifications of the websites, shown by macOS.
    let pageNotifications = PageNotificationCenter(system: UserNotificationsBridge())
    /// Languages of the pages' translation (task 9.3).
    let translationLanguages = TranslationLanguages(defaults: .standard)
    /// Updates of the app itself (task 8.4); nil in the builds that don't update themselves (`AppUpdates`).
    let updater: (any AppUpdater)?
    /// The Mac's app notifications, relayed to the services under the app's names (`AppLifecycle`).
    let lifecycle = AppLifecycleRelay()

    init() {
        lifecycle.start()
        let extensions = Self.makeExtensionManager()
        self.extensions = extensions
        extensionWindows = ExtensionWindows(sink: extensions.controller)
        extensionWindows.manager = extensions
        extensions.host = extensionWindows
        extensions.permissionPrompter = ExtensionPermissionAlert()
        extensionSync = Self.makeExtensionSync(manager: extensions)
        sync = SyncService(defaults: .standard, extensions: extensionSync, otherMacs: otherMacs, directory: Self.syncDirectory)
        sync.platformDevice = .mac
        pages = WebConfigurationFactory { extensions.attach(to: $0) }
        #if !APP_STORE
            let chromium = EngineChoice.current() == .chromium ? CEFEngine.start() : nil
            engine = chromium ?? pages
            runningEngine = chromium == nil ? .webKit : .chromium
        #else
            engine = pages
            runningEngine = .webKit
        #endif
        let hasBlocker = engine.capabilities.contentBlocking == .requestFilter || ContentBlockerService.isAvailable
        contentBlocker = hasBlocker ? ContentBlockerService(defaults: .standard) : nil
        updater = Self.makeUpdater()
        connectVault()
    }

    /// The vault follows the account of sync: started with it, opened by its flows, locked by the Mac's events.
    private func connectVault() {
        let (vault, sync, clipboard) = (vault, sync, vaultClipboard)
        sync.vault = vault
        sync.onVaultRootKey = { key in
            Task { await vault.open(rootKey: key) }
        }
        vault.clockLead = { sync.clockOffset ?? 0 }
        vault.onLock.append { clipboard.forget() }
        vaultLockEvents.start(locking: vault)
        // The pages talk to the filling only while the vault is on; the unit tests' host would read the user's own
        // setting (same app identifier): its pages keep the filling.
        if !TestEnvironment.isUnitTestHost() {
            setVaultFill(enabled: vault.isEnabled)
            vault.onEnabledChange.append { [weak self] in self?.setVaultFill(enabled: $0) }
        }
    }

    /// The blocker's lists, for an engine that compiles them or one that asks about each request.
    func startContentBlocker() {
        guard engine.capabilities.contentBlocking == .requestFilter else {
            contentBlocker?.start()
            return
        }
        // Never in the tests (no folder).
        if let directory = Self.applicationSupport?.appendingPathComponent("Blocklists") {
            contentBlocker?.start(filterLists: FilterListStore(directory: directory))
            #if !APP_STORE
                (engine as? CEFEngine)?.waitBeforeFirstLoad { [contentBlocker] in await contentBlocker?.waitForLists() }
            #endif
        }
    }

    private func setVaultFill(enabled: Bool) {
        WebConfigurationFactory.setVaultFill(enabled: enabled)
        #if !APP_STORE
            (engine as? CEFEngine)?.setVaultFill(enabled: enabled)
        #endif
    }

    private static func makeUpdater() -> (any AppUpdater)? {
        guard AppUpdates.areAvailable(info: Bundle.main.infoDictionary ?? [:], isUnitTestHost: TestEnvironment.isUnitTestHost()) else {
            return nil
        }
        // Same condition as `SparkleUpdater`.
        #if !APP_STORE
            return SparkleUpdater()
        #else
            return nil
        #endif
    }

    /// `Application Support` of the app; nil during tests (unit tests and test store): nothing is written there.
    private static var applicationSupport: URL? {
        guard !TestEnvironment.usesInMemoryStore() else {
            return nil
        }
        return AppDirectories.applicationSupport
    }

    /// `Application Support/Sync`.
    private static var syncDirectory: URL? {
        applicationSupport?.appendingPathComponent("Sync")
    }

    /// Settings of the signed-in account, in `Application Support/Sync` (`SyncService` picks the file when its sync
    /// starts, review SY11); during tests (unit tests and test store), in memory.
    private static func makeExtensionSync(manager: ExtensionManager) -> ExtensionSyncAdapter {
        ExtensionSyncAdapter(manager: manager, synced: SyncedExtensions(url: nil))
    }

    /// In the unit tests' host app and with a test store (UI tests), a non-persistent controller, with nothing saved or
    /// loaded (same settings and same container as the app).
    private static func makeExtensionManager() -> ExtensionManager {
        guard let applicationSupport else {
            return ExtensionManager(configuration: .nonPersistent(), store: ExtensionStateStore(defaults: nil), directory: nil)
        }
        return ExtensionManager(
            configuration: .default(),
            store: ExtensionStateStore(defaults: .standard),
            directory: ExtensionInstallDirectory.directory(in: applicationSupport),
        )
    }

    /// What each browser session gets: these services, the system's dialogs and its own sign-in windows.
    var sessionServices: SessionServices {
        SessionServices(
            engine: engine,
            favicons: favicons,
            downloads: downloads,
            contentBlocker: contentBlocker,
            dialogs: pageDialogs,
            notifications: pageNotifications,
            externalApps: .system,
            otherMacs: otherMacs,
            translationLanguages: translationLanguages,
            makePopupWindows: { PopupWindowManager(settings: $0) },
            closePeek: { PeekActions.close(in: $0) },
        )
    }
}
