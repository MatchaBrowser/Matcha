import MatchaCore
import MatchaMac
import OSLog
import WebKit

/// A profile's data, for WebKit: its data store.
extension WKWebsiteDataStore: BrowserProfile {
    /// “Clear cookies and website data” (site settings, task 5.2): cookies, storage, caches and other data of the
    /// website, without touching other websites.
    @discardableResult
    public func removeData(forHost host: String) async -> Int {
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        let records = await dataRecords(ofTypes: types)
        let matching = records.filter { WebsiteDataMatcher.matches(recordName: $0.displayName, host: host) }
        guard !matching.isEmpty else {
            Logger.permissions.info("No data to clear for \(host, privacy: .private)")
            return 0
        }
        await removeData(ofTypes: types, for: matching)
        Logger.permissions.info("Data cleared for \(host, privacy: .private) (\(matching.count, privacy: .public) records)")
        return matching.count
    }

    public func removeAllData() async {
        await removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
    }
}
