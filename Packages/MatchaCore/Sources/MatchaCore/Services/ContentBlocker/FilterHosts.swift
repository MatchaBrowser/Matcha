import Foundation

/// Hosts named by a filter: `example.com` with its subdomains, `example.*` under any suffix. Pure type.
nonisolated struct FilterHosts: Sendable {
    /// A host and what it can be named by, worked out once for all the filters.
    struct Host {
        /// The host, then each domain it is under.
        let domains: [String]
        /// The same without its suffix (“www.example”, “example”).
        let names: [String]

        init(_ host: String) {
            domains = Self.parents(of: host)
            let site = URL(string: "https://\(host)/").flatMap(SiteDomain.site(of:))
            let suffix = site.flatMap { site in site.firstIndex(of: ".").map { site[$0...].count } }
            names = suffix.map { Self.parents(of: String(host.dropLast($0))) } ?? []
        }

        private static func parents(of host: String) -> [String] {
            sequence(first: host[...]) { part in
                part.firstIndex(of: ".").map { part[part.index(after: $0)...] }
            }.map(String.init)
        }
    }

    private var domains: Set<String> = []
    /// Without their `.*`.
    private var names: Set<String> = []

    var isEmpty: Bool {
        domains.isEmpty && names.isEmpty
    }

    mutating func insert(_ host: String) {
        if host.hasSuffix(".*") {
            names.insert(String(host.dropLast(2)))
        } else {
            domains.insert(host)
        }
    }

    func contains(_ host: Host) -> Bool {
        (!domains.isEmpty && host.domains.contains(where: domains.contains)) ||
            (!names.isEmpty && host.names.contains(where: names.contains))
    }
}
