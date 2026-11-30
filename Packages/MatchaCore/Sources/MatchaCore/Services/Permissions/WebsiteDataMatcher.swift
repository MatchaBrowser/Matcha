import Foundation

/// Website data records (WebKit: their `displayName`) that belong to a website, without the Public Suffix List.
public nonisolated enum WebsiteDataMatcher {
    /// True if record `recordName` (its `displayName`: usually the registrable domain, “google.com”, or a whole host,
    /// “localhost”) covers `host` (“mail.google.com”): same host, or a host under this domain. Another website that
    /// only shares a suffix (“notgoogle.com”) is never targeted. Neither loses its “www.”: “www.google.com” is already
    /// under “google.com”, and a record named “www.com” covered every `.com` website (review SV4).
    public static func matches(recordName: String, host: String) -> Bool {
        let name = normalized(recordName)
        let host = normalized(host)
        guard !name.isEmpty, !host.isEmpty else {
            return false
        }
        return host == name || host.hasSuffix(".\(name)")
    }

    private static func normalized(_ value: String) -> String {
        var value = value.trimmingCharacters(in: .whitespaces).lowercased()
        if value.hasSuffix(".") {
            value.removeLast()
        }
        return value
    }
}
