import Foundation
@testable import Matcha
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import Testing
import WebKit

/// The engine contract of the app's scripts (task 14.2) on its WebKit adapter: messages come from the app's own world
/// only, with the frame that sent them (WB1, WB2); answers settle the script's promise; a function runs only in the
/// frame named.
@MainActor
@Suite(.webKit)
struct PageScriptContractTests {
    private final class Recorder: PageScriptMessageHandler, PageScriptReplyingHandler {
        var messages: [PageScriptMessage] = []
        var answer: Result<Int, PageScriptContractError> = .success(42)

        func receive(_ message: PageScriptMessage) {
            messages.append(message)
        }

        func receive(_ message: PageScriptMessage, reply: PageScriptReply) {
            messages.append(message)
            switch answer {
            case let .success(value): reply(value)
            case .failure: reply.refuse("Refused")
            }
        }
    }

    enum PageScriptContractError: Error {
        case refused
    }

    private let world = ScriptWorld(name: "MatchaContractTests")
    private let recorder = Recorder()
    private let webView: BrowserWebView

    init() {
        webView = BrowserWebView(frame: .zero, configuration: WKWebViewConfiguration())
    }

    private var scripts: any PageScriptInstalling {
        webView.configuration.userContentController
    }

    private func load(address: String = "https://example.com:8443/page") async throws {
        webView.loadHTMLString("<html><head><title>contract</title></head><body></body></html>", baseURL: URL(string: address))
        try await waitUntil { webView.title == "contract" && !webView.isLoading }
    }

    @Test func `a message reaches the app's recipient with its frame and page`() async throws {
        scripts.receiveMessages(named: "probe", in: world, with: recorder)
        scripts.install(PageScript(
            source: "__matcha.recipient('probe').post({ hello: 1 });",
            injection: .documentEnd,
            mainFrameOnly: true,
            world: .app(world),
        ))
        try await load()
        try await waitUntil { !recorder.messages.isEmpty }
        let message = try #require(recorder.messages.first)
        #expect((message.body as? [String: Any])?["hello"] as? Int == 1)
        #expect(message.frame.isMainFrame)
        #expect(message.frame.origin == FrameOrigin(scheme: "https", host: "example.com", port: 8443))
        #expect(message.frame.url?.host() == "example.com")
        #expect(message.page === webView)
    }

    @Test func `the page's world can't reach the app's recipients`() async throws {
        scripts.receiveMessages(named: "probe", in: world, with: recorder)
        try await load()
        let inPage = try await webView
            .evaluateJavaScript("typeof window.webkit?.messageHandlers?.probe + ' ' + typeof window.__matcha") as? String
        #expect(inPage == "undefined undefined")
        let inWorld = try await webView.callScript(
            "return typeof __matcha.recipient('probe')?.post;",
            arguments: [:],
            in: nil,
            world: world,
        ) as? String
        #expect(inWorld == "function")

        scripts.stopReceivingMessages(named: "probe", in: world)
        let removed = try await webView.callScript(
            "return __matcha.recipient('probe') === null;",
            arguments: [:],
            in: nil,
            world: world,
        ) as? Bool
        #expect(removed == true)
    }

    @Test func `an answer settles the script's promise, a refusal rejects it`() async throws {
        scripts.receiveMessagesWithReply(named: "ask", in: world, with: recorder)
        try await load()
        let body = "return await __matcha.recipient('ask').request('question');"
        let answered = try await webView.callScript(body, arguments: [:], in: nil, world: world)
        #expect(answered as? Int == 42)

        recorder.answer = .failure(.refused)
        await #expect(throws: (any Error).self) {
            try await webView.callScript(body, arguments: [:], in: nil, world: world)
        }
    }

    @Test func `a frame of another engine is never run elsewhere`() async throws {
        try await load()
        let foreign = PageFrame(
            isMainFrame: true,
            origin: FrameOrigin(scheme: "https", host: "example.com", port: 8443),
            url: nil,
            handle: NSObject(),
        )
        await #expect(throws: PageScriptError.self) {
            try await webView.callScript("return 1;", arguments: [:], in: foreign, world: world)
        }
    }

    @Test func `the WebKit script keeps the time and frames asked`() {
        let script = WKUserScript(PageScript(source: "1;", injection: .documentEnd, mainFrameOnly: true, world: .app(world)))
        #expect(script.source == WebKitScriptBridge.source + "1;")
        #expect(script.injectionTime == .atDocumentEnd)
        #expect(script.isForMainFrameOnly)
        let page = WKUserScript(PageScript(source: "2;", injection: .documentStart, mainFrameOnly: false, world: .page))
        #expect(page.source == "2;")
        #expect(page.injectionTime == .atDocumentStart)
        #expect(!page.isForMainFrameOnly)
    }

    @Test(arguments: [
        (FrameOrigin(scheme: "https", host: "example.com", port: 0), "https://example.com"),
        (FrameOrigin(scheme: "https", host: "example.com", port: 443), "https://example.com"),
        (FrameOrigin(scheme: "http", host: "example.com", port: 8080), "http://example.com:8080"),
        (FrameOrigin(scheme: "https", host: "::1", port: 0), "https://[::1]"),
        (FrameOrigin(scheme: "https", host: "", port: 0), nil),
        (FrameOrigin(scheme: "file", host: "", port: 0), nil),
    ])
    func `the vault reads a frame's web origin from the engine`(origin: FrameOrigin, expected: String?) {
        let frame = PageFrame(isMainFrame: false, origin: origin, url: nil, handle: NSObject())
        #expect(VaultPageForms.origin(of: frame) == expected)
    }
}
