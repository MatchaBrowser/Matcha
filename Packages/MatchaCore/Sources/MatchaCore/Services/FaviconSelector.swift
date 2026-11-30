import Foundation

/// Choice of a page's icon among those it declares.
public nonisolated enum FaviconSelector {
    /// Size assumed for a vector icon or one declared “any”.
    public static let scalableSize = 1024
    /// Usual size of an `apple-touch-icon` that does not specify it.
    public static let appleTouchIconSize = 180
    /// Assumed size of an icon without any indication.
    public static let unknownSize = 16
    /// Most addresses tried for one page, `/favicon.ico` included: a page that declares hundreds of icons, or whose
    /// icons don't answer, doesn't hold the lookup for long (review SV2).
    public static let maximumURLs = 8

    /// Addresses to try, from best to worst: the largest first, in page order for equal sizes, then `/favicon.ico` at
    /// the root of the website. Without duplicates, `maximumURLs` at most. An encrypted page's icon never comes
    /// unencrypted (audit W8).
    public static func urlsToTry(candidates: [FaviconCandidate], pageURL: URL) -> [URL] {
        let schemes: Set<String> = pageURL.scheme?.lowercased() == "https" ? ["https", "data"] : ["http", "https", "data"]
        let ranked = candidates
            .filter { schemes.contains($0.url.scheme?.lowercased() ?? "") }
            .enumerated()
            .sorted { lhs, rhs in
                let (left, right) = (size(of: lhs.element), size(of: rhs.element))
                return left != right ? left > right : lhs.offset < rhs.offset
            }
            .map(\.element.url)
        var urls: [URL] = []
        for url in ranked where !urls.contains(url) && urls.count < maximumURLs - 1 {
            urls.append(url)
        }
        if let fallback = defaultIconURL(for: pageURL), !urls.contains(fallback) {
            urls.append(fallback)
        }
        return urls
    }

    /// Estimated size of an icon, in pixels.
    public static func size(of candidate: FaviconCandidate) -> Int {
        if let declared = largestDeclaredSize(candidate.sizes) {
            return declared
        }
        if candidate.type.lowercased().contains("svg") || candidate.url.pathExtension.lowercased() == "svg" {
            return scalableSize
        }
        if candidate.rel.lowercased().contains("apple-touch-icon") {
            return appleTouchIconSize
        }
        return unknownSize
    }

    /// Largest size in the `sizes` attribute (“16x16 32x32” → 32), nil if it gives none.
    public static func largestDeclaredSize(_ sizes: String) -> Int? {
        let tokens = sizes.lowercased().split(separator: " ")
        if tokens.contains("any") {
            return scalableSize
        }
        return tokens.compactMap { $0.split(separator: "x").first.flatMap { Int($0) } }.max()
    }

    /// `/favicon.ico` at the root of the website of `pageURL`, for a web page.
    public static func defaultIconURL(for pageURL: URL) -> URL? {
        guard ["http", "https"].contains(pageURL.scheme?.lowercased() ?? ""),
              var components = URLComponents(url: pageURL, resolvingAgainstBaseURL: false),
              components.host?.isEmpty == false
        else {
            return nil
        }
        components.user = nil
        components.password = nil
        components.path = "/favicon.ico"
        components.query = nil
        components.fragment = nil
        return components.url
    }
}
