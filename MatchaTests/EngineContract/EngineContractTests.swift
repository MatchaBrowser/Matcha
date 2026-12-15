import Foundation
import MatchaCore
import Testing

/// The engine contract (task 14.9), the same tests on the fake engine and on the adapters of WebKit and CEF (compiled in
/// the test app of Packages/MatchaEngineCEF too, task 15.8): what the core relies on
/// from any engine. WB1: a message comes with the frame that sent it, never the tab's address. WB2: only a world of the
/// app's own reaches the app's recipients. TR1: the address of a load is not the displayed document's.
@MainActor
@Suite(.webKit)
struct EngineContractTests {
    private final class Recorder: PageScriptMessageHandler, PageScriptReplyingHandler {
        var messages: [PageScriptMessage] = []

        func receive(_ message: PageScriptMessage) {
            messages.append(message)
        }

        func receive(_ message: PageScriptMessage, reply: PageScriptReply) {
            messages.append(message)
            reply("answer to \(message.body)")
        }
    }

    private let world = ScriptWorld(name: "MatchaEngineContract")

    private func origin(of address: URL) -> FrameOrigin {
        FrameOrigin(scheme: address.scheme ?? "", host: address.host() ?? "", port: address.port ?? 0)
    }

    /// A tab of a Space-like host on the engine, with its navigation delegate.
    private func tab(on harness: any EngineHarness) -> (TabManager, BrowserTab) {
        let manager = TabManager(profile: harness.engine.makeEphemeralProfile(), services: SessionServices(engine: harness.engine))
        let tab = manager.insertTab(configuration: harness.makeConfiguration(), after: nil, select: true)
        return (manager, tab)
    }

    @Test(arguments: EngineKind.allCases)
    func `a message reaches the app's recipient with the frame that sent it (WB1)`(kind: EngineKind) async throws {
        let harness = makeHarness(kind)
        let (manager, tab) = tab(on: harness)
        let page = tab.makePageIfNeeded()
        let recorder = Recorder()
        page.pageScripts.receiveMessages(named: "contract", in: world, with: recorder)
        try await harness.show(harness.address, title: "contract", in: tab)

        _ = try await harness.post("hello", to: "contract", from: .app(world), in: page)
        try await waitUntil { !recorder.messages.isEmpty }
        let message = try #require(recorder.messages.first)
        #expect(message.body as? String == "hello")
        #expect(message.frame.isMainFrame)
        #expect(message.frame.origin == origin(of: harness.address))
        #expect(message.page === page)
        _ = manager
    }

    @Test(arguments: EngineKind.allCases)
    func `the page's own world reaches no recipient of the app (WB2)`(kind: EngineKind) async throws {
        let harness = makeHarness(kind)
        let (manager, tab) = tab(on: harness)
        let page = tab.makePageIfNeeded()
        let recorder = Recorder()
        page.pageScripts.receiveMessages(named: "contract", in: world, with: recorder)
        try await harness.show(harness.address, title: "contract", in: tab)

        _ = try await harness.post("from the page", to: "contract", from: .page, in: page)
        #expect(try await !holds(within: .milliseconds(300)) { !recorder.messages.isEmpty })

        page.pageScripts.stopReceivingMessages(named: "contract", in: world)
        await #expect(throws: (any Error).self) {
            _ = try await harness.post("after", to: "contract", from: .app(world), in: page)
        }
        #expect(recorder.messages.isEmpty)
        _ = manager
    }

    @Test(arguments: EngineKind.allCases)
    func `a message waiting for an answer gets it`(kind: EngineKind) async throws {
        let harness = makeHarness(kind)
        let (manager, tab) = tab(on: harness)
        let page = tab.makePageIfNeeded()
        let recorder = Recorder()
        page.pageScripts.receiveMessagesWithReply(named: "ask", in: world, with: recorder)
        try await harness.show(harness.address, title: "contract", in: tab)

        let answer = try await harness.post("question", to: "ask", from: .app(world), in: page)
        #expect(answer as? String == "answer to question")
        _ = manager
    }

    @Test(arguments: EngineKind.allCases)
    func `a function never runs in a frame of another engine`(kind: EngineKind) async throws {
        let harness = makeHarness(kind)
        let (manager, tab) = tab(on: harness)
        let page = tab.makePageIfNeeded()
        try await harness.show(harness.address, title: "contract", in: tab)
        let foreign = PageFrame(
            isMainFrame: true,
            origin: origin(of: harness.address),
            url: harness.address,
            handle: NSObject(),
        )
        await #expect(throws: PageScriptError.self) {
            try await page.callScript("return 1;", arguments: [:], in: foreign, world: world)
        }
        _ = manager
    }

    @Test(arguments: EngineKind.allCases)
    func `the displayed document is not the load in progress (TR1)`(kind: EngineKind) async throws {
        let harness = makeHarness(kind)
        let (manager, tab) = tab(on: harness)
        try await harness.show(harness.address, title: "contract", in: tab)
        #expect(tab.documentURL == harness.address)
        #expect(tab.displayedURL == harness.address)

        try await harness.startPageNavigation(to: harness.pendingAddress, in: tab)
        try await waitUntil { tab.url == harness.pendingAddress }
        // The page's own load: the address being loaded never passes for the displayed document.
        #expect(tab.documentURL == harness.address)
        #expect(tab.displayedURL == harness.address)
        _ = manager
    }

    @Test(arguments: EngineKind.allCases)
    func `the pages of a profile use its data`(kind: EngineKind) {
        let engine = makeHarness(kind).engine
        let profile = engine.makeEphemeralProfile()
        #expect(!profile.isPersistent)
        let configuration = engine.makeConfiguration(for: profile)
        #expect(configuration.profile === profile)
        #expect(configuration.makePage().pageConfiguration.profile === profile)
    }
}
