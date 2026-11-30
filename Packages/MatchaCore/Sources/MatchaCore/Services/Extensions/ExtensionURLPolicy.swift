import Foundation

/// Addresses an extension may open or load in a tab (`tabs.create`, `tabs.update`, `windows.create`, audit E4): web
/// pages, an empty page, and its own pages (the scheme and host of `extensionBaseURL`, given by the engine). Never a
/// local file (the tab would read its whole folder), `data:`, `javascript:`, `blob:`, another extension's pages or
/// the app's own schemes: no permission covers them. Pure type.
public nonisolated enum ExtensionURLPolicy {
    public static func allows(_ url: URL, from extensionBaseURL: URL?) -> Bool {
        let scheme = url.scheme?.lowercased()
        switch scheme {
        case "http", "https":
            return true
        case "about":
            return url.absoluteString.lowercased() == "about:blank"
        default:
            guard let base = extensionBaseURL, let baseScheme = base.scheme?.lowercased(), scheme == baseScheme else {
                return false
            }
            return url.host() != nil && url.host() == base.host()
        }
    }
}
