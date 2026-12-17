import Foundation
import MatchaCore

/// The engine that shows the pages (Settings > Advanced, task 16.7), read at launch: changing it takes a relaunch. Each
/// engine keeps its own website data (cookies, sign-ins); tabs, Spaces, history, notes and the vault are common.
nonisolated enum EngineChoice: String, CaseIterable, Identifiable {
    case webKit
    case chromium

    static let key = "browserEngine"

    var id: Self {
        self
    }

    /// Names of products: never translated.
    var name: String {
        switch self {
        case .webKit: "WebKit"
        case .chromium: "Chromium"
        }
    }

    /// Chromium comes with the app for Apple silicon only (`scripts/fetch-cef.sh`), and never in the Mac App Store's.
    static var isChromiumIncluded: Bool {
        #if arch(arm64) && !APP_STORE
            true
        #else
            false
        #endif
    }

    /// The choice saved in `defaults`; without one, Chromium where it is included (the user's choice for a new
    /// installation). Data brought from the sandbox save WebKit, which holds their sign-ins (`ContainerImport`).
    static func current(
        defaults: UserDefaults = .standard,
        isChromiumIncluded: Bool = isChromiumIncluded,
        isUnitTestHost: Bool = TestEnvironment.isUnitTestHost(),
    ) -> EngineChoice {
        // The unit tests' own pages are WebKit's; Chromium's tests have an app of their own (scripts/test-cef.sh).
        guard isChromiumIncluded, !isUnitTestHost else {
            return .webKit
        }
        return defaults.string(forKey: key).flatMap(EngineChoice.init(rawValue:)) ?? .chromium
    }
}
