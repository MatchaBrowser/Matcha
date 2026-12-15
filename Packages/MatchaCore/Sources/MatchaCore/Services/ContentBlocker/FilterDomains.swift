/// Domains blocked as a whole: most filters of the lists, hundreds of thousands, kept as numbers. Pure type.
nonisolated struct FilterDomains: Sendable {
    private var hashes: Set<UInt64> = []

    mutating func insert(_ domain: some Sequence<UInt8>) {
        hashes.insert(Self.hash(domain))
    }

    mutating func merge(_ other: FilterDomains) {
        if hashes.count < other.hashes.count {
            hashes = other.hashes.union(hashes)
        } else {
            hashes.formUnion(other.hashes)
        }
    }

    mutating func remove(_ domain: some Sequence<UInt8>) {
        hashes.remove(Self.hash(domain))
    }

    /// True if `host` is one of them or under one; lowercased.
    func contains(_ host: ArraySlice<UInt8>) -> Bool {
        var rest = host
        while !rest.isEmpty {
            if hashes.contains(Self.hash(rest)) {
                return true
            }
            guard let dot = rest.firstIndex(of: UInt8(ascii: ".")) else {
                return false
            }
            rest = rest[(dot + 1)...]
        }
        return false
    }

    /// FNV-1a.
    private static func hash(_ bytes: some Sequence<UInt8>) -> UInt64 {
        bytes.reduce(0xCBF2_9CE4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01B3 }
    }
}
