import MatchaCore
import MatchaMac
import Observation
import OSLog
import WebKit

/// The app's web extensions (task 6.3): a single `WKWebExtensionController`, plugged into the configuration of all
/// pages (`WebConfigurationFactory`), private windows included; extensions see and inject nothing there as long as they
/// do not have access to private data (`hasAccessToPrivateData`, denied by default, as in Safari).
///
/// - Loading: `load(_:identifier:)` (installed with `ExtensionInstaller`); at launch (`start`), the enabled extensions of
///   `Application Support/Extensions/<identifier>/` (`ExtensionInstallDirectory`). The identifier sets the address of
///   the extension's pages (`webkit-extension://<identifier>/`) and its storage, kept from one launch to the next
///   (persistent controller, `.default()`).
/// - User decisions (permissions, websites, private windows): remembered by `ExtensionStateStore`, restored at each
///   load; nothing is ever granted without the user.
/// - Windows, tabs and the pages opened for extensions: `host` (`ExtensionHost`, interface given by the app); answers
///   to WebKit: `ExtensionControllerDelegate`; buttons: `toolbar` (audit C3). One for the app (`AppEnvironment`).
@MainActor
@Observable
public final class ExtensionManager: NSObject {
    /// Scheme of the extension pages (options, popup, background).
    public nonisolated static let scheme = "webkit-extension"

    @ObservationIgnored public let controller: WKWebExtensionController
    /// The app's windows as extensions see them, owned by the manager; nil (no interface): nothing opens.
    @ObservationIgnored public var host: (any ExtensionHost)?
    @ObservationIgnored public let store: ExtensionStateStore
    /// Folder of the installed extensions; nil (tests): nothing loaded at launch.
    @ObservationIgnored public let directory: URL?
    /// Asks the user what an extension requests: the app's alert; without it, every request is denied.
    @ObservationIgnored public var permissionPrompter: any ExtensionPermissionPrompting = RefusingPermissionPrompter()
    /// Extensions whose request waits for the user: one at a time each (audit E5).
    @ObservationIgnored public var promptingContexts: Set<ObjectIdentifier> = []
    /// Loaded extensions, by identifier.
    public private(set) var contexts: [String: WKWebExtensionContext] = [:]
    /// Installed extensions, loaded or not, by identifier (task 6.4): what is needed to show them in the settings.
    public private(set) var installed: [String: WKWebExtension] = [:]
    /// Folders of `directory`, read at creation and after each installation or removal: never from a view (audit C7).
    public private(set) var installedFolders: [String] = []
    /// Extension buttons next to the address (task 6.5).
    @ObservationIgnored public private(set) lazy var toolbar = ExtensionToolbar(manager: self)
    /// Answers to WebKit (the controller holds it weakly).
    @ObservationIgnored public private(set) lazy var controllerDelegate = ExtensionControllerDelegate(manager: self)
    /// Answers to native messages (refused), spaced out per extension.
    @ObservationIgnored public var nativeMessages = NativeMessageThrottle()
    /// Extensions that already had a native message refused (one log line each).
    @ObservationIgnored public var nativeMessageSenders: Set<String> = []
    @ObservationIgnored public var isStarted = false
    /// Removed with the manager (tests), without `deinit` (`NotificationObservation`).
    @ObservationIgnored public var observers: [NotificationObservation] = []
    /// Last operation started on each extension (`serialized`).
    @ObservationIgnored public var operations: [String: Task<Void, Never>] = [:]

    public init(configuration: WKWebExtensionController.Configuration, store: ExtensionStateStore, directory: URL?) {
        // Extension pages (popup, options, background): presented to websites as Safari, like the tabs.
        let pages = WKWebViewConfiguration()
        pages.applicationNameForUserAgent = WebConfigurationFactory.applicationNameForUserAgent
        WebInspection.apply(to: pages.preferences)
        configuration.webViewConfiguration = pages
        controller = WKWebExtensionController(configuration: configuration)
        self.store = store
        self.directory = directory
        super.init()
        refreshInstalledFolders()
        controller.delegate = controllerDelegate
        observeContexts()
        // Developer tools: extension pages inspectable (Safari > Develop) depending on the setting.
        observers.append(NotificationObservation(of: WebInspection.didChange) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.contexts.values.forEach { $0.isInspectable = WebInspection.isEnabled() }
            }
        })
    }

    /// True for the address of an extension page.
    public nonisolated static func isExtensionURL(_ url: URL?) -> Bool {
        url?.scheme?.lowercased() == scheme
    }

    /// Plugs the extensions into a page configuration (`WebConfigurationFactory`).
    public func attach(to configuration: WKWebViewConfiguration) {
        configuration.webExtensionController = controller
    }

    /// Extension of which `url` is a page, if it is loaded.
    public func context(for url: URL) -> WKWebExtensionContext? {
        controller.extensionContext(for: url)
    }

    // MARK: Loading

    /// Reads the installed extension `identifier` (extensions folder or an app's `.appex`) without loading it; it joins
    /// `installed`.
    @discardableResult
    public func read(_ identifier: String) async throws -> WKWebExtension {
        let webExtension: WKWebExtension
        if var state = store.state(for: identifier), let path = state.appExtensionPath {
            let url = URL(filePath: path)
            guard let bundle = Bundle(url: url) else {
                throw ExtensionError.notInstalled(identifier)
            }
            // Signature checked off the main thread (review EX7). Another bundle at the same place (other identifier,
            // other team, altered signature): not loaded. Installed before its identity was kept: kept now (EX9).
            let identity = await SafariExtensionFinder.identity(ofAppExtensionAt: url)
            if let known = state.appExtensionIdentity, identity != known {
                throw ExtensionError.identityChanged(identifier)
            }
            webExtension = try await WKWebExtension(appExtensionBundle: bundle)
            if state.appExtensionIdentity == nil, let identity {
                state.appExtensionIdentity = identity
                store.setState(state, for: identifier)
            }
        } else if let directory {
            webExtension = try await WKWebExtension(resourceBaseURL: directory.appendingPathComponent(identifier, isDirectory: true))
        } else {
            throw ExtensionError.notInstalled(identifier)
        }
        installed[identifier] = webExtension
        return webExtension
    }

    /// Reads the extensions folder again: at launch, after an installation or a removal.
    public func refreshInstalledFolders() {
        installedFolders = directory.map { ExtensionInstallDirectory.installedExtensions(in: $0).map(\.identifier) } ?? []
    }

    /// Loads `webExtension` under identifier `identifier`, with the decisions remembered for it; it is now enabled.
    @discardableResult
    public func load(_ webExtension: WKWebExtension, identifier: String) throws -> WKWebExtensionContext {
        guard ExtensionInstallDirectory.isValidIdentifier(identifier) else {
            throw ExtensionError.invalidIdentifier(identifier)
        }
        guard contexts[identifier] == nil else {
            throw ExtensionError.alreadyLoaded(identifier)
        }
        let context = WKWebExtensionContext(for: webExtension)
        context.uniqueIdentifier = webExtensionIdentifier(for: identifier)
        let addressHost = store.state(for: identifier)?.baseURLHost ?? identifier
        if let baseURL = URL(string: "\(Self.scheme)://\(addressHost)/") {
            context.baseURL = baseURL
        }
        context.isInspectable = WebInspection.isEnabled()
        (store.state(for: identifier) ?? ExtensionState()).apply(to: context)
        // WebKit asks for the open windows during loading: they must be up to date.
        host?.update(beforeLoading: true)
        try controller.load(context)
        contexts[identifier] = context
        installed[identifier] = webExtension
        store.setState(state(of: context, identifier: identifier, isEnabled: true), for: identifier)
        let errors = webExtension.errors.count
        Logger.extensions.info("Extension loaded (\(identifier, privacy: .private), \(errors, privacy: .public) manifest error(s))")
        return context
    }

    /// Unloads extension `identifier` (its decisions are remembered).
    public func unload(identifier: String) {
        guard let context = contexts.removeValue(forKey: identifier) else {
            return
        }
        saveState(of: context, identifier: identifier)
        do {
            try controller.unload(context)
            Logger.extensions.info("Extension unloaded (\(identifier, privacy: .private))")
        } catch {
            Logger.extensions.error("Extension not unloaded: \(error.logSummary, privacy: .public)")
        }
    }

    /// Forgets the uninstalled extension `identifier` (`+Installed`).
    public func forget(_ identifier: String) {
        installed[identifier] = nil
    }

    /// Matcha's identifier for `context` (settings, folder), if it is loaded.
    public func identifier(of context: WKWebExtensionContext) -> String? {
        contexts.first { $0.value === context }?.key
    }
}
