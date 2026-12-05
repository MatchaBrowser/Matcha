/// Texts by website (selectors, scriptlets); those of “example.*” are under “example”, without a suffix. Pure type.
nonisolated struct FilterTexts: Sendable {
    private var domains: [String: Set<String>] = [:]
    private var names: [String: Set<String>] = [:]

    mutating func insert(_ text: String, for domain: String) {
        if domain.hasSuffix(".*") {
            names[String(domain.dropLast(2)), default: []].insert(text)
        } else {
            domains[domain, default: []].insert(text)
        }
    }

    mutating func merge(_ other: FilterTexts) {
        domains.merge(other.domains) { $0.union($1) }
        names.merge(other.names) { $0.union($1) }
    }

    func texts(for host: FilterHosts.Host) -> Set<String> {
        var found: Set<String> = []
        host.domains.forEach { found.formUnion(domains[$0] ?? []) }
        host.names.forEach { found.formUnion(names[$0] ?? []) }
        return found
    }
}
