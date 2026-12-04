import Foundation
@testable import Matcha
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import Testing
import WebKit

/// The engine and its profiles (task 14.5), on WebKit's adapter: one profile's data per profile, the pages made with
/// it, and nothing on disk with a test store.
@MainActor
@Suite(.webKit)
struct BrowserEngineContractTests {
    private let engine: any BrowserEngine = WebConfigurationFactory()

    @Test func `the pages of a profile use its data`() {
        let profile = engine.makeEphemeralProfile()
        #expect(!profile.isPersistent)
        let configuration = engine.makeConfiguration(for: profile)
        #expect(configuration.profile === profile)
        let page = configuration.makePage()
        #expect(page.pageConfiguration.profile === profile)
    }

    @Test func `a session keeps one profile per profile record, in memory with a test store`() throws {
        let session = try BrowserSession(container: BrowserSchema.makeContainer(inMemory: true))
        let record = try #require(session.profiles.first)
        let first = session.engineProfile(for: record)
        #expect(session.engineProfile(for: record) === first)
        #expect(!first.isPersistent)
        #expect(session.spaces.first?.tabManager.profile === first)
        session.forgetEngineProfile(of: record.id)
        #expect(session.engineProfile(for: record) !== first)
    }

    @Test func `the WebKit engine says what it offers`() {
        let capabilities = engine.capabilities
        #expect(capabilities.extensionSources == [.appExtension, .package])
        #expect(capabilities.webExtensions)
        #expect(capabilities.contentRuleFormat == .webKitJSON)
        #expect(capabilities.isolatedWorlds && capabilities.webInspector && capabilities.pdfExport && capabilities.printing)
    }
}
