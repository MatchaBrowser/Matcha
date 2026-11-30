import Foundation

/// Origin of a page: scheme, host and port, key of the permission decisions (task 5.2). Scheme and host are lowercase;
/// the port is kept only if it differs from the scheme's (WebKit gives 0 for the default port). No origin without a
/// host (local file, `about:`, `data:`): nothing is remembered there.
public nonisolated struct SiteOrigin: Hashable, Sendable {
    public let scheme: String
    public let host: String
    /// Explicit port; nil for the scheme's default port.
    public let port: Int?

    public init?(scheme: String, host: String, port: Int?) {
        var host = host.lowercased()
        // IPv6: kept without brackets, put back in the key.
        if host.hasPrefix("["), host.hasSuffix("]") {
            host = String(host.dropFirst().dropLast())
        }
        if host.hasSuffix(".") {
            host.removeLast()
        }
        let scheme = scheme.lowercased()
        guard !scheme.isEmpty, !host.isEmpty else {
            return nil
        }
        self.scheme = scheme
        self.host = host
        self.port = port.flatMap { $0 > 0 && $0 != Self.defaultPort(of: scheme) ? $0 : nil }
    }

    public init?(url: URL) {
        guard let scheme = url.scheme, let host = url.host(percentEncoded: false) else {
            return nil
        }
        self.init(scheme: scheme, host: host, port: url.port)
    }

    /// Reads a saved key (`key`) back.
    public init?(key: String) {
        guard let url = URL(string: key) else {
            return nil
        }
        self.init(url: url)
    }

    /// Origin of a website (http or https); nil for any other page.
    public static func web(of url: URL?) -> SiteOrigin? {
        guard let origin = url.flatMap(SiteOrigin.init(url:)), origin.isWeb else {
            return nil
        }
        return origin
    }

    public static func defaultPort(of scheme: String) -> Int? {
        ["http": 80, "https": 443][scheme]
    }

    /// Saved key: “https://example.com”, “http://localhost:8080”, “http://[::1]:3000”.
    public var key: String {
        "\(scheme)://\(hostForAddress)\(port.map { ":\($0)" } ?? "")"
    }

    public var isWeb: Bool {
        scheme == "http" || scheme == "https"
    }

    /// A website in a secure context (`window.isSecureContext`, review WB2): https, or http on this Mac (`localhost`,
    /// `*.localhost`, 127.0.0.0/8, `::1`).
    public var isSecureContext: Bool {
        if scheme == "https" {
            return true
        }
        guard scheme == "http" else {
            return false
        }
        let isLoopbackIPv4 = host.hasPrefix("127.") && host.split(separator: ".").count == 4 && host.allSatisfy { $0.isNumber || $0 == "." }
        return host == "localhost" || host.hasSuffix(".localhost") || host == "::1" || isLoopbackIPv4
    }

    /// Displayed host: without “www.”, with the port if it is not the default one.
    public var displayHost: String {
        let domain = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        let shown = domain.contains(":") ? "[\(domain)]" : domain
        return port.map { "\(shown):\($0)" } ?? shown
    }

    /// Name shown in the banner, the panel and the settings: the host, preceded by the scheme if it is not https
    /// (“http://localhost:8080”) to tell apart two origins of the same host.
    public var displayName: String {
        scheme == "https" ? displayHost : "\(scheme)://\(displayHost)"
    }

    private var hostForAddress: String {
        host.contains(":") ? "[\(host)]" : host
    }
}
