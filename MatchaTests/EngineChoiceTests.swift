import Foundation
@testable import Matcha
import MatchaCore
import Testing

/// The engine read at launch (task 16.7).
struct EngineChoiceTests {
    private let suites = TestDefaults("EngineChoiceTests")

    @Test func `a new installation starts with Chromium where it is included`() {
        let defaults = suites.make()
        #expect(EngineChoice.current(defaults: defaults, isChromiumIncluded: true, isUnitTestHost: false) == .chromium)
        #expect(EngineChoice.current(defaults: defaults, isChromiumIncluded: false, isUnitTestHost: false) == .webKit)
    }

    @Test(arguments: EngineChoice.allCases)
    func `the saved choice is used`(choice: EngineChoice) {
        let defaults = suites.make()
        defaults.set(choice.rawValue, forKey: EngineChoice.key)
        #expect(EngineChoice.current(defaults: defaults, isChromiumIncluded: true, isUnitTestHost: false) == choice)
    }

    @Test func `a saved Chromium on a Mac without it, or in the unit tests, gives WebKit`() {
        let defaults = suites.make()
        defaults.set(EngineChoice.chromium.rawValue, forKey: EngineChoice.key)
        #expect(EngineChoice.current(defaults: defaults, isChromiumIncluded: false, isUnitTestHost: false) == .webKit)
        #expect(EngineChoice.current(defaults: defaults, isChromiumIncluded: true, isUnitTestHost: true) == .webKit)
    }

    /// CEF starts only in its own NSApplication, named by the Info.plist.
    @Test func `the app's principal class is Chromium's`() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "NSPrincipalClass") as? String == "MatchaCEFApplication")
    }
}
