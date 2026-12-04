import MatchaCore
import MatchaTestSupport
import Testing

/// What an engine offers (task 15.0): the app's scripts need worlds of its own, the blocker's format follows its way of
/// blocking.
@MainActor
struct BrowserEngineCapabilitiesTests {
    private func capabilities(isolatedWorlds: Bool, blocking: BrowserEngineCapabilities.ContentBlocking?) -> BrowserEngineCapabilities {
        BrowserEngineCapabilities(
            extensionSources: [],
            contentBlocking: blocking,
            isolatedWorlds: isolatedWorlds,
            webInspector: false,
            pdfExport: false,
            printing: false,
            protectedMedia: false,
        )
    }

    @Test func `the tabs' scripts go only into worlds of the app's own`() {
        let scripts = FakePageScripts()
        TabPageScripts.install(in: scripts, capabilities: capabilities(isolatedWorlds: true, blocking: nil))
        #expect(!scripts.scripts.isEmpty)
        #expect(!scripts.scripts.contains { $0.world == .page && $0.source.contains(PageScriptBridge.name) })

        let without = FakePageScripts()
        TabPageScripts.install(in: without, capabilities: capabilities(isolatedWorlds: false, blocking: nil))
        #expect(without.scripts.isEmpty)
        #expect(!without.reaches(PageAudioScript.handlerName, from: .app(PageAudioScript.world)))
    }

    @Test func `compiled rules have a format, a request filter none`() {
        #expect(capabilities(isolatedWorlds: true, blocking: .compiledRules(.webKitJSON)).contentRuleFormat == .webKitJSON)
        #expect(capabilities(isolatedWorlds: true, blocking: .requestFilter).contentRuleFormat == nil)
        #expect(capabilities(isolatedWorlds: true, blocking: nil).contentRuleFormat == nil)
        #expect(!capabilities(isolatedWorlds: true, blocking: nil).webExtensions)
    }

    /// No script of the app names an engine's own JavaScript API: they all go through the bridge.
    @Test func `the tabs' scripts use the neutral bridge`() {
        let scripts = FakePageScripts()
        TabPageScripts.install(in: scripts, capabilities: capabilities(isolatedWorlds: true, blocking: nil))
        let sources = scripts.scripts.map(\.source) + [NoteEditorScript.source, PageTranslationScript.source]
        for source in sources {
            #expect(!source.contains("webkit"))
            #expect(!source.contains("messageHandlers"))
        }
        #expect(sources.contains { $0.contains(PageScriptBridge.name) })
    }
}
