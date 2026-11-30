@testable import Matcha
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import Testing
import WebKit

/// The WebKit adapter's conversion of a navigation's kind (phase 14): the rules read `NavigationKind` only.
struct NavigationKindTests {
    @Test(arguments: [
        (WKNavigationType.linkActivated, NavigationKind.linkActivated),
        (.formSubmitted, .formSubmitted),
        (.backForward, .backForward),
        (.reload, .reload),
        (.formResubmitted, .formResubmitted),
        (.other, .other),
    ])
    func `each WebKit kind has its own`(type: WKNavigationType, kind: NavigationKind) {
        #expect(NavigationKind(type) == kind)
    }

    @Test func `an unknown kind counts as other`() throws {
        let unknown = try #require(WKNavigationType(rawValue: 1000))
        #expect(NavigationKind(unknown) == .other)
    }
}
