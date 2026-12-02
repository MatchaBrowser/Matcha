import Foundation
import MatchaCore

/// An engine without WebKit (task 14.9): profiles in memory, pages whose loads, documents, messages and requests are
/// driven by the test (`FakeBrowserPage`). The core runs on it as on WebKit; the contract tests run on both.
@MainActor
public final class FakeBrowserEngine: BrowserEngine {
    public init() {}

    /// Worlds of the app's own and nothing more.
    public static let capabilities = BrowserEngineCapabilities(
        extensionSources: [],
        contentBlocking: nil,
        isolatedWorlds: true,
        webInspector: false,
        pdfExport: false,
        printing: false,
        protectedMedia: false,
    )

    public var capabilities: BrowserEngineCapabilities {
        Self.capabilities
    }

    /// Profiles kept “on disk”, by identifier.
    public private(set) var storedProfiles: [UUID: FakeBrowserProfile] = [:]
    /// Pages made by this engine, oldest first.
    public private(set) var pages: [FakeBrowserPage] = []

    public func makeProfile(id: UUID) -> any BrowserProfile {
        let profile = FakeBrowserProfile(id: id)
        storedProfiles[id] = profile
        return profile
    }

    public func makeEphemeralProfile() -> any BrowserProfile {
        FakeBrowserProfile(id: nil)
    }

    public func defaultProfile() -> any BrowserProfile {
        FakeBrowserProfile(id: nil, isPersistent: true)
    }

    public func makeConfiguration(for profile: any BrowserProfile) -> any BrowserPageConfiguration {
        FakePageConfiguration(engine: self, profile: profile, scripts: FakePageScripts.forTabs())
    }

    public func storedProfileIDs() async -> [UUID] {
        Array(storedProfiles.keys)
    }

    public func removeStoredProfile(id: UUID) async throws {
        storedProfiles[id] = nil
    }

    public func makeAppPage(
        content: any AppPageContent,
        installScripts: (any PageScriptInstalling) -> Void,
        events _: any AppPageEvents,
    ) -> any BrowserPage {
        let scripts = FakePageScripts()
        installScripts(scripts)
        let configuration = FakePageConfiguration(engine: self, profile: FakeBrowserProfile(id: nil), scripts: scripts)
        configuration.servedSchemes.insert(content.scheme)
        return make(with: configuration)
    }

    public func make(with configuration: FakePageConfiguration) -> FakeBrowserPage {
        let page = FakeBrowserPage(configuration: configuration)
        pages.append(page)
        return page
    }
}

/// A profile's data, in memory: what was erased is recorded.
@MainActor
public final class FakeBrowserProfile: BrowserProfile {
    public let id: UUID?
    public let isPersistent: Bool
    public private(set) var clearedHosts: [String] = []
    public private(set) var clearedAll = 0

    public init(id: UUID?, isPersistent: Bool? = nil) {
        self.id = id
        self.isPersistent = isPersistent ?? (id != nil)
    }

    public func removeData(forHost host: String) async -> Int {
        clearedHosts.append(host)
        return 1
    }

    public func removeAllData() async {
        clearedAll += 1
    }
}

/// What the fake pages of a profile are made from: its scripts are shared by the pages made from it, like WebKit's
/// content controller; a new tab whose configuration is already used gets a copy with its own (`forNewTab`).
@MainActor
public final class FakePageConfiguration: BrowserPageConfiguration {
    public unowned let engine: FakeBrowserEngine
    public let profile: any BrowserProfile
    public let scripts: FakePageScripts
    public var servedSchemes: Set<String> = []
    public private(set) var authorizedViewers: [URL] = []
    public fileprivate(set) var isUsed = false

    public init(engine: FakeBrowserEngine, profile: any BrowserProfile, scripts: FakePageScripts) {
        self.engine = engine
        self.profile = profile
        self.scripts = scripts
    }

    public func forNewTab() -> any BrowserPageConfiguration {
        guard isUsed else {
            isUsed = true
            return self
        }
        let copy = FakePageConfiguration(engine: engine, profile: profile, scripts: FakePageScripts.forTabs())
        copy.servedSchemes = servedSchemes
        copy.isUsed = true
        return copy
    }

    public func makePage() -> any BrowserPage {
        engine.make(with: self)
    }

    public func servesScheme(_ scheme: String) -> Bool {
        servedSchemes.contains(scheme)
    }

    public func authorizeSourceViewer(_ url: URL) {
        authorizedViewers.append(url)
    }
}
