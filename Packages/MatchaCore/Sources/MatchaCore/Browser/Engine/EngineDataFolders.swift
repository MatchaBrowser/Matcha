import Foundation

/// Where an engine that keeps the website data of its profiles in folders chosen by the app puts them (task 15.0):
/// `Engines/<engine>/Profiles/<profile>` in Application Support, one folder per engine, since an engine can't read
/// another's cookies or storage. The data of Matcha itself (Spaces, tabs, history, vault, notes) stay common to every
/// engine. WebKit chooses the place of its own stores (`WKWebsiteDataStore(forIdentifier:)`) and doesn't use this:
/// its data stay where they are, with nothing to move.
public nonisolated struct EngineDataFolders: Sendable {
    /// The engine's folder: its own files (caches, logs) and its profiles.
    public let root: URL

    /// `engine`: a stable name, never shown (“CEF”).
    public init(engine: String, applicationSupport: URL) {
        root = applicationSupport
            .appendingPathComponent("Engines", isDirectory: true)
            .appendingPathComponent(engine, isDirectory: true)
    }

    /// In the app's Application Support; nil if the system gives none.
    public init?(engine: String) {
        guard let directory = AppDirectories.applicationSupport else {
            return nil
        }
        self.init(engine: engine, applicationSupport: directory)
    }

    /// Folder of the profiles' own folders, for an engine that wants them all under one of its choice.
    public var profiles: URL {
        root.appendingPathComponent("Profiles", isDirectory: true)
    }

    /// Folder of the data of profile `id`; the engine creates it.
    public func profile(_ id: UUID) -> URL {
        profiles.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    /// The profiles whose folder exists; other files are ignored.
    public func storedProfileIDs() -> [UUID] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: profiles.path)) ?? []
        return names.compactMap(UUID.init(uuidString:)).sorted { $0.uuidString < $1.uuidString }
    }

    /// Erases the folder of profile `id`; nothing if it is absent.
    public func removeProfile(_ id: UUID) throws {
        let folder = profile(id)
        if FileManager.default.fileExists(atPath: folder.path) {
            try FileManager.default.removeItem(at: folder)
        }
    }
}
