import Foundation

/// The app's own folders in the user's Application Support and Caches. A sandboxed app (a Mac App Store version) gets
/// them in its container; an app outside the sandbox (Matcha, for Chromium: task 16.7) shares those folders with every
/// other app, so its own files go in a folder named after its identifier, as other Mac apps do.
public nonisolated enum AppDirectories {
    /// Set by macOS in a sandboxed app's environment.
    static let containerKey = "APP_SANDBOX_CONTAINER_ID"

    /// The app's Application Support; nil if the system gives none.
    public static var applicationSupport: URL? {
        own(.applicationSupportDirectory)
    }

    /// The app's Caches; nil if the system gives none.
    public static var caches: URL? {
        own(.cachesDirectory)
    }

    /// The app's own folder in `base`: `base` itself in a container, otherwise its folder named after
    /// `bundleIdentifier` (none: `base`, as the core's own tests).
    public static func own(in base: URL, bundleIdentifier: String?, environment: [String: String]) -> URL {
        guard environment[containerKey] == nil, let bundleIdentifier, !bundleIdentifier.isEmpty else {
            return base
        }
        return base.appendingPathComponent(bundleIdentifier, isDirectory: true)
    }

    private static func own(_ directory: FileManager.SearchPathDirectory) -> URL? {
        FileManager.default.urls(for: directory, in: .userDomainMask).first.map {
            own(in: $0, bundleIdentifier: Bundle.main.bundleIdentifier, environment: ProcessInfo.processInfo.environment)
        }
    }

    /// Whether the app runs in a sandbox container.
    public static var isSandboxed: Bool {
        ProcessInfo.processInfo.environment[containerKey] != nil
    }
}
