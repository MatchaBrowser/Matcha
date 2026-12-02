import MatchaCore
import MatchaMac
import WebKit

/// WebKit as the app's engine: its configurations are the pages' (`WebConfigurationFactory`), its data stores the
/// profiles.
extension WebConfigurationFactory: BrowserEngine {
    public var capabilities: BrowserEngineCapabilities {
        Self.capabilities
    }

    /// WebKit's: `WKWebExtension` (Safari extensions of apps, packages from a file), compiled rule lists, content
    /// worlds, the Web Inspector, `createPDF` and `printOperation`, FairPlay through Encrypted Media Extensions.
    public static let capabilities = BrowserEngineCapabilities(
        extensionSources: [.appExtension, .package],
        contentBlocking: .compiledRules(.webKitJSON),
        isolatedWorlds: true,
        webInspector: true,
        pdfExport: true,
        printing: true,
        protectedMedia: true,
    )

    public func makeProfile(id: UUID) -> any BrowserProfile {
        WKWebsiteDataStore(forIdentifier: id)
    }

    public func makeEphemeralProfile() -> any BrowserProfile {
        WKWebsiteDataStore.nonPersistent()
    }

    public func defaultProfile() -> any BrowserProfile {
        WKWebsiteDataStore.default()
    }

    public func makeConfiguration(for profile: any BrowserProfile) -> any BrowserPageConfiguration {
        guard let store = profile as? WKWebsiteDataStore else {
            preconditionFailure("A profile of another engine")
        }
        return makeConfiguration(websiteDataStore: store)
    }

    public func storedProfileIDs() async -> [UUID] {
        await WKWebsiteDataStore.allDataStoreIdentifiers
    }

    public func removeStoredProfile(id: UUID) async throws {
        try await WKWebsiteDataStore.remove(forIdentifier: id)
    }
}
