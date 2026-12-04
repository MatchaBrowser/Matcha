import MatchaCore

/// A profile's website data. Task 15.2: every page uses CEF's own context (`Engines/CEF/Default`); one context per
/// profile, and the erasing, come with task 15.6.
@MainActor
final class CEFProfile: BrowserProfile {
    let isPersistent: Bool

    init(isPersistent: Bool) {
        self.isPersistent = isPersistent
    }

    func removeData(forHost _: String) async -> Int {
        0
    }

    func removeAllData() async {}
}
