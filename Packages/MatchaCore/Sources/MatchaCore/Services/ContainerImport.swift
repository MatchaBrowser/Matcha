import Foundation

/// Brings the data of the versions of Matcha that ran in macOS's sandbox (until task 16.7), which kept them in the app's
/// container, to the folders of an app outside it: tabs, history, notes, sync and extensions (Application Support),
/// WebKit's website data and the settings. Copied, never moved: the container stays as it was. On an APFS disk, the
/// copies take no room and no time. Pure type.
public nonisolated struct ContainerImport {
    /// The container's `Library`.
    let container: URL
    /// The user's `Library`.
    let library: URL
    let bundleIdentifier: String

    public init(container: URL, library: URL, bundleIdentifier: String) {
        self.container = container
        self.library = library
        self.bundleIdentifier = bundleIdentifier
    }

    /// The running app's; nil in the sandbox, or without an identifier.
    public init?(bundleIdentifier: String? = Bundle.main.bundleIdentifier) {
        guard !AppDirectories.isSandboxed, let bundleIdentifier, !bundleIdentifier.isEmpty,
              let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first
        else {
            return nil
        }
        self.init(
            container: library.appending(path: "Containers/\(bundleIdentifier)/Data/Library", directoryHint: .isDirectory),
            library: library,
            bundleIdentifier: bundleIdentifier,
        )
    }

    /// SwiftData's default store: its presence says that the app has data in a folder.
    private static let store = "default.store"
    /// What macOS itself puts in a container's Application Support.
    private static let systemFolders: Set<String> = ["AddressBook", "CrashReporter", "SyncServices", "iCloud"]
    /// WebKit's folders with one folder per profile or extension: each of those is copied on its own.
    private static let sharedFolders: Set<String> = ["WebsiteData", "WebsiteDataStore", "WebExtensions"]

    private var source: URL {
        container.appending(path: "Application Support", directoryHint: .isDirectory)
    }

    private var destination: URL {
        library.appending(path: "Application Support/\(bundleIdentifier)", directoryHint: .isDirectory)
    }

    /// Data in the container, none yet outside: the first launch outside the sandbox.
    public var isNeeded: Bool {
        let manager = FileManager.default
        return manager.fileExists(atPath: source.appending(path: Self.store).path)
            && !manager.fileExists(atPath: destination.appending(path: Self.store).path)
    }

    /// Copies the files and gives the settings to save (`UserDefaults`, which the running app already reads). The store
    /// comes last: an import that stopped halfway starts again at the next launch, over what it had copied.
    public func run() throws -> [String: Any] {
        let webKit = container.appending(path: "WebKit", directoryHint: .isDirectory)
        let ownWebKit = library.appending(path: "WebKit/\(bundleIdentifier)", directoryHint: .isDirectory)
        for name in try contents(of: webKit) {
            let folder = webKit.appending(path: name)
            if Self.sharedFolders.contains(name) {
                for item in try contents(of: folder) {
                    try copy(folder.appending(path: item), to: ownWebKit.appending(path: name).appending(path: item))
                }
            } else {
                try copy(folder, to: ownWebKit.appending(path: name))
            }
        }
        let settings = try settings()
        let names = try contents(of: source).filter { !Self.systemFolders.contains($0) }
        // The store's main file after its journal, which holds its latest changes.
        for name in names.filter({ $0 != Self.store }) + [Self.store] {
            try copy(source.appending(path: name), to: destination.appending(path: name))
        }
        return settings
    }

    private func settings() throws -> [String: Any] {
        let file = container.appending(path: "Preferences/\(bundleIdentifier).plist")
        guard FileManager.default.fileExists(atPath: file.path) else {
            return [:]
        }
        let values = try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil)
        return values as? [String: Any] ?? [:]
    }

    /// Names in `folder`; none if it doesn't exist.
    private func contents(of folder: URL) throws -> [String] {
        guard FileManager.default.fileExists(atPath: folder.path) else {
            return []
        }
        return try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
    }

    /// Copies `item` under a temporary name, then gives it its own: it is whole or absent. What an earlier attempt, or
    /// the app's tests, left there under that name is replaced.
    private func copy(_ item: URL, to place: URL) throws {
        let manager = FileManager.default
        let folder = place.deletingLastPathComponent()
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        let partial = folder.appending(path: ".\(place.lastPathComponent).importing")
        try? manager.removeItem(at: partial)
        try manager.copyItem(at: item, to: partial)
        if manager.fileExists(atPath: place.path) {
            try manager.removeItem(at: place)
        }
        try manager.moveItem(at: partial, to: place)
    }
}
