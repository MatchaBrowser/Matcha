import MatchaCore
import MatchaMac
import WebKit

public extension ContentBlockerService {
    /// At app launch: the shipped lists in WebKit's store (`start(store:)`).
    func start() {
        start(store: WKContentRuleListStore.default())
    }
}
