import CEFBridge
import Foundation
import MatchaCore
import OSLog

/// A profile's website data for CEF: a context of its own, in its folder or in memory (private window); the engine's own
/// without one. CEF has nothing to erase a website's data: the DevTools protocol does it, from a page of the profile that
/// nobody sees.
@MainActor
final class CEFProfile: BrowserProfile {
    let isPersistent: Bool
    /// nil: the engine's own data.
    let context: MCEFContext?
    let storageKeys: CEFStorageKeys

    private init(folder: URL?, context: MCEFContext?) {
        isPersistent = folder != nil
        self.context = context
        storageKeys = CEFStorageKeys(folder: folder)
    }

    static func stored(in folder: URL) -> CEFProfile {
        CEFProfile(folder: folder, context: MCEFContext(cachePath: folder.path))
    }

    static func inMemory() -> CEFProfile {
        CEFProfile(folder: nil, context: MCEFContext(cachePath: nil))
    }

    /// The engine's own data, in `folder` (chosen when CEF starts).
    static func engineDefault(in folder: URL) -> CEFProfile {
        CEFProfile(folder: folder, context: nil)
    }

    /// The cookies that reach `host` and those of its subdomains, and their storage.
    @discardableResult
    func removeData(forHost host: String) async -> Int {
        await withHiddenPage { view in
            let cookies = await view.devTools("Network.getAllCookies")?["cookies"] as? [[String: Any]] ?? []
            let matching = cookies.filter { Self.covers(cookieDomain: $0["domain"] as? String ?? "", host: host) }
            for cookie in matching {
                // A cookie kept apart for each website that embeds it is found by that key too.
                let keys = ["name", "domain", "path", "partitionKey"]
                _ = await view.devTools("Network.deleteCookies", cookie.filter { keys.contains($0.key) })
            }
            let storage = storageKeys.keys.filter { WebsiteDataMatcher.matches(recordName: host, host: CEFStorageKeys.host(of: $0)) }
            await clearStorage(storage, with: view)
            Logger.cef.info("Data cleared for \(host, privacy: .private) (\(matching.count + storage.count, privacy: .public) records)")
            return matching.count + storage.count
        } ?? 0
    }

    func removeAllData() async {
        await withHiddenPage { view in
            _ = await view.devTools("Network.clearBrowserCookies")
            _ = await view.devTools("Network.clearBrowserCache")
            await clearStorage(storageKeys.keys, with: view)
        }
    }

    private func clearStorage(_ keys: Set<String>, with view: MCEFBrowserView) async {
        var erased: Set<String> = []
        for key in keys {
            let parameters = ["storageKey": key, "storageTypes": "all"]
            if await view.devTools("Storage.clearDataForStorageKey", parameters) != nil {
                erased.insert(key)
            }
        }
        storageKeys.forget(erased)
    }

    /// nil if CEF made no page within a few seconds.
    private func withHiddenPage<Result>(_ work: (MCEFBrowserView) async -> Result) async -> Result? {
        let view = MCEFBrowserView(frame: .zero, context: context, createsBrowser: true)
        defer { view.close() }
        for _ in 0 ..< 100 {
            if await view.devTools("Page.getFrameTree") != nil {
                return await work(view)
            }
            try? await Task.sleep(for: .milliseconds(50))
        }
        Logger.cef.error("Website data not cleared: no page")
        return nil
    }

    /// A cookie that reaches `host` (its own, or its parent domain's), or one of a subdomain of `host`.
    nonisolated static func covers(cookieDomain: String, host: String) -> Bool {
        let domain = cookieDomain.hasPrefix(".") ? String(cookieDomain.dropFirst()) : cookieDomain
        return WebsiteDataMatcher.matches(recordName: domain, host: host) || WebsiteDataMatcher.matches(recordName: host, host: domain)
    }
}
