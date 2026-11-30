import Foundation
import MatchaCore
import MatchaMac
import OSLog
import WebKit

/// Installs extensions (task 6.4): a file (`.crx`, `.xpi`, `.zip`) or an unpacked folder is prepared in a temporary
/// folder, then, once accepted, moved to `Application Support/Extensions/<identifier>/`; an app's Safari extension
/// stays in its app. On installation, the requested permissions and websites are granted (the user has just seen them),
/// private windows only if the user chose so; then the extension is loaded.
@MainActor
public final class ExtensionInstaller {
    public let manager: ExtensionManager
    private let stagingRoot: URL

    public init(manager: ExtensionManager, stagingRoot: URL? = nil) {
        self.manager = manager
        self.stagingRoot = stagingRoot ?? FileManager.default.temporaryDirectory.appendingPathComponent(
            "ExtensionInstall",
            isDirectory: true,
        )
    }

    /// Prepares the extension of the file or folder `url`. `preferredIdentifier`: the one it has on your other Macs
    /// (offer received by sync), used if it is new here; if it is installed here, the file is its update (`placement`).
    public func prepare(fileAt url: URL, preferredIdentifier: String? = nil) async throws -> ExtensionInstallCandidate {
        let staging = stagingRoot.appendingPathComponent(UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: stagingRoot, withIntermediateDirectories: true)
            // Off the main thread, without links, within size limits (audits E3 and E6).
            let publisher = try await ExtensionUnpacker.unpack(url, into: staging)
            let root = try Self.manifestFolder(in: staging)
            guard let file = ExtensionManifestFile(folder: root) else {
                throw ExtensionInstallError.noManifest
            }
            let webExtension = try await WKWebExtension(resourceBaseURL: root)
            let name = webExtension.displayName ?? file.name
            let (identifier, mode) = placement(name: name, publisher: publisher, preferredIdentifier: preferredIdentifier)
            var candidate = ExtensionInstallCandidate(
                identifier: identifier,
                webExtension: webExtension,
                source: .package(root: root, staging: staging, fileName: url.lastPathComponent),
                mode: mode,
                publisher: publisher,
            )
            await describeUpdate(&candidate)
            return candidate
        } catch {
            try? FileManager.default.removeItem(at: staging)
            throw ExtensionInstallError(error)
        }
    }

    /// Prepares an app's Safari extension: the app vouches for it, so installing it again is an update; only the same
    /// signed extension updates the installed one (review EX4), never another one with a similar identifier.
    public func prepare(_ appExtension: SafariAppExtension) async throws -> ExtensionInstallCandidate {
        let identity = await SafariExtensionFinder.identity(ofAppExtensionAt: appExtension.extensionURL)
        let installed = installedIdentifier(of: appExtension, identity: identity)
        let taken = Set(manager.installedIdentifiers)
        guard let identifier = installed ?? ExtensionIdentifier.forAppExtension(
                  bundleIdentifier: appExtension.bundleIdentifier,
                  avoiding: taken,
              ),
              let bundle = Bundle(url: appExtension.extensionURL)
        else {
            throw ExtensionInstallError.unreadable
        }
        do {
            let webExtension = try await WKWebExtension(appExtensionBundle: bundle)
            var candidate = ExtensionInstallCandidate(
                identifier: identifier,
                webExtension: webExtension,
                source: .appExtension(appExtension),
                mode: installed != nil ? .update(previousVersion: installedVersion(of: identifier)) : .new,
            )
            candidate.appExtensionIdentity = identity
            await describeUpdate(&candidate)
            return candidate
        } catch {
            throw ExtensionInstallError(error)
        }
    }

    /// The installed extension that `appExtension` is: the same signed identity, or the same `.appex` for one installed
    /// before its identity was kept.
    private func installedIdentifier(of appExtension: SafariAppExtension, identity: String?) -> String? {
        manager.installedIdentifiers.first { identifier in
            guard let state = manager.store.state(for: identifier), let path = state.appExtensionPath else {
                return false
            }
            if let known = state.appExtensionIdentity {
                return known == identity
            }
            return path == appExtension.extensionURL.path
        }
    }

    /// Installs `candidate` (accepted by the user) and loads it. An update replaces the installed version and keeps its
    /// data and the user's refusals (audit E2); a replacement then uninstalls the extension it replaces, data included
    /// (audit E1). If the new version can't be loaded, the previous one comes back, folder and decisions (audit E6).
    /// Never at the same time as another operation on this extension (review EX21).
    public func install(_ candidate: ExtensionInstallCandidate, allowsPrivateWindows: Bool) async throws {
        try await manager.serialized(candidate.identifier) { [self] in
            try await performInstall(candidate, allowsPrivateWindows: allowsPrivateWindows)
        }
    }

    private func performInstall(_ candidate: ExtensionInstallCandidate, allowsPrivateWindows: Bool) async throws {
        let identifier = candidate.identifier
        let previous = manager.store.state(for: identifier)
        let wasLoaded = manager.contexts[identifier] != nil
        manager.unload(identifier: identifier)
        let swap: FolderSwap?
        do {
            swap = try placeFiles(of: candidate)
        } catch {
            // Files not put in place: the installed version is still there, and loads again (review EX20).
            if wasLoaded {
                await reload(identifier)
            }
            throw error
        }
        do {
            manager.store.setState(
                state(for: candidate, previous: candidate.isUpdate ? previous : nil, allowsPrivateWindows: allowsPrivateWindows),
                for: identifier,
            )
            let installed = try await manager.read(identifier)
            try manager.load(installed, identifier: identifier)
        } catch {
            swap?.restore()
            manager.refreshInstalledFolders()
            if let previous {
                manager.store.setState(previous, for: identifier)
                if wasLoaded {
                    await reload(identifier)
                }
            } else {
                manager.store.removeState(for: identifier)
            }
            throw error
        }
        await swap?.finish()
        manager.refreshInstalledFolders()
        if case let .replacement(replaced, _) = candidate.mode {
            await manager.uninstall(identifier: replaced)
        }
        let kind = switch candidate.mode {
        case .new: "installed"
        case .update: "updated"
        case .replacement: "replaced"
        }
        Logger.extensions.info("Extension \(kind, privacy: .public) (\(identifier, privacy: .private))")
    }

    /// The previous version, restored, loads again; a failure is logged: it stays unloaded until the next launch
    /// (review TR4).
    private func reload(_ identifier: String) async {
        do {
            try await manager.load(manager.read(identifier), identifier: identifier)
        } catch {
            Logger.extensions.error("Previous version not loaded again: \(error.logSummary, privacy: .public)")
        }
    }

    /// Decisions of the installed version (audit E2: what it asks for, minus what the user refused).
    private func state(for candidate: ExtensionInstallCandidate, previous: ExtensionState?, allowsPrivateWindows: Bool) -> ExtensionState {
        var state = previous ?? ExtensionState()
        let webExtension = candidate.webExtension
        state.applyRequests(
            permissions: Set(webExtension.requestedPermissions.map(\.rawValue)),
            patterns: Set(webExtension.requestedPermissionMatchPatterns.map(\.string)),
            optionalPermissions: Set(webExtension.optionalPermissions.map(\.rawValue)),
            optionalPatterns: Set(webExtension.optionalPermissionMatchPatterns.map(\.string)),
        )
        if case let .appExtension(appExtension) = candidate.source {
            state.appExtensionPath = appExtension.extensionURL.path
            state.appExtensionIdentity = candidate.appExtensionIdentity
            // An address websites can't guess (review EX8); an update keeps the one its pages' data is under.
            state.baseURLHost = previous == nil ? ExtensionIdentifier.random() : previous?.baseURLHost
        } else {
            state.appExtensionPath = nil
            state.appExtensionIdentity = nil
            state.baseURLHost = nil
        }
        state.hasAccessToPrivateData = allowsPrivateWindows
        state.isEnabled = true
        state.publisher = candidate.publisher ?? previous?.publisher
        state.version = webExtension.version
        return state
    }

    /// Puts the unpacked folder in place: the previous version is kept aside until the new one loads (`FolderSwap`).
    private func placeFiles(of candidate: ExtensionInstallCandidate) throws -> FolderSwap? {
        guard case let .package(root, staging, _) = candidate.source else {
            return nil
        }
        defer { Task { await FileRemoval.remove(staging) } }
        guard let directory = manager.directory else {
            throw ExtensionInstallError.unreadable
        }
        return try FolderSwap(placing: root, at: directory.appendingPathComponent(candidate.identifier, isDirectory: true))
    }

    /// Discards `candidate` (refused): its temporary folder is erased.
    public func discard(_ candidate: ExtensionInstallCandidate) {
        if case let .package(_, staging, _) = candidate.source {
            Task { await FileRemoval.remove(staging) }
        }
    }

    /// Folder of the manifest: `folder` itself, or its single subfolder (archive of a folder).
    public static func manifestFolder(in folder: URL) throws -> URL {
        let manifest = ExtensionInstallDirectory.manifestName
        if FileManager.default.fileExists(atPath: folder.appendingPathComponent(manifest).path) {
            return folder
        }
        let children = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: .skipsHiddenFiles,
        )) ?? []
        let folders = children.filter {
            $0.lastPathComponent != "__MACOSX" && (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
        }
        guard folders.count == 1, FileManager.default.fileExists(atPath: folders[0].appendingPathComponent(manifest).path) else {
            throw ExtensionInstallError.noManifest
        }
        return folders[0]
    }
}
