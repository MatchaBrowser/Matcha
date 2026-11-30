import Foundation

/// Icon declared by a page (`<link rel="icon">`, `apple-touch-icon`…).
public nonisolated struct FaviconCandidate: Equatable, Sendable {
    public var url: URL
    public var rel: String
    /// Value of the `sizes` attribute: “32x32”, “16x16 32x32”, “any”…
    public var sizes: String
    /// Declared MIME type: “image/png”, “image/svg+xml”…
    public var type: String

    public init(url: URL, rel: String, sizes: String = "", type: String = "") {
        self.url = url
        self.rel = rel
        self.sizes = sizes
        self.type = type
    }

    /// Reads an element of the array returned by `extractionScript`.
    public init?(dictionary: [String: Any]) {
        guard let href = dictionary["href"] as? String, let url = URL(string: href) else {
            return nil
        }
        self.init(
            url: url,
            rel: dictionary["rel"] as? String ?? "",
            sizes: dictionary["sizes"] as? String ?? "",
            type: dictionary["type"] as? String ?? "",
        )
    }

    /// World of the icon scripts (`FaviconPageReader` too): the page can't modify it.
    public static let world = ScriptWorld(name: "MatchaFavicons")

    /// JavaScript function body that lists the declared icons, with their absolute addresses.
    public static let extractionScript = """
    const selector = 'link[rel~="icon" i], link[rel~="apple-touch-icon" i], link[rel~="apple-touch-icon-precomposed" i]';
    return Array.from(document.querySelectorAll(selector)).map(link => ({
        href: link.href,
        rel: link.rel,
        sizes: link.getAttribute('sizes') || '',
        type: link.type || ''
    }));
    """

    /// Icons declared by the displayed `page`. The script runs in a separate JavaScript world, which the page cannot
    /// modify.
    @MainActor
    public static func extract(from page: any PageScriptRunning) async -> [FaviconCandidate] {
        let result = try? await page.callScript(extractionScript, arguments: [:], in: nil, world: world)
        let links = result as? [[String: Any]] ?? []
        return links.compactMap(FaviconCandidate.init(dictionary:))
    }
}
