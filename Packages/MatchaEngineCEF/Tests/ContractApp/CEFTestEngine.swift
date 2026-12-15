import Foundation
import MatchaCore
import MatchaEngineCEF
import Testing

/// Chromium starts once in a process: every test shares it, with a website of its own.
@MainActor
enum CEFTestEngine {
    private static var started: CEFEngine?
    nonisolated(unsafe) static var status: CInt = 1

    private static var sharedSite: TestSite?

    static func startSite() async {
        sharedSite = try? await TestSite()
    }

    static func startEngine() {
        started = CEFEngine.start()
    }

    static var site: TestSite {
        guard let sharedSite else {
            fatalError("The test site did not start")
        }
        return sharedSite
    }

    static var engine: any BrowserEngine {
        guard let started else {
            fatalError("CEF did not start")
        }
        return started
    }
}

nonisolated enum EngineKind: String, CaseIterable, Sendable {
    case cef
}

@MainActor
func makeHarness(_: EngineKind) -> any EngineHarness {
    CEFEngineHarness()
}
