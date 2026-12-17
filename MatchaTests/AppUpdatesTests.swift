import Foundation
@testable import Matcha
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import Testing

/// Which builds update themselves (task 8.4).
struct AppUpdatesTests {
    private let published: [String: Any] = [
        AboutVersion.releaseVersionKey: "1.0.0",
        AppUpdates.feedKey: "https://example.com/appcast.xml",
        AppUpdates.publicKeyKey: "key",
    ]

    @Test func `a published build updates itself, never in the unit tests`() {
        #expect(AppUpdates.areAvailable(info: published, isUnitTestHost: false))
        #expect(!AppUpdates.areAvailable(info: published, isUnitTestHost: true))
    }

    @Test(arguments: [AboutVersion.releaseVersionKey, AppUpdates.feedKey, AppUpdates.publicKeyKey])
    func `not without a published version, a feed and a key`(missing: String) {
        var info = published
        info[missing] = ""
        #expect(!AppUpdates.areAvailable(info: info, isUnitTestHost: false))
        info[missing] = nil
        #expect(!AppUpdates.areAvailable(info: info, isUnitTestHost: false))
    }

    @Test func `the app's feed is served over HTTPS`() throws {
        let feed = try #require(Bundle.main.infoDictionary?[AppUpdates.feedKey] as? String)
        #expect(URL(string: feed)?.scheme == "https")
    }
}
