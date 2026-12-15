import Foundation

/// The filters that hide elements of the pages (“example.com##.ad”), as style sheets. Those for every website are tens of
/// thousands of classes and identifiers: a page only gets the ones its elements have. Pure type.
nonisolated struct ElementFilter: Sendable {
    /// “.ad” and “#ad”, for every website.
    private var tokens: Set<String> = []
    /// Other selectors for every website.
    private var others: Set<String> = []
    private var specific = FilterTexts()
    private var exceptions = FilterTexts()
    private var exceptionsEverywhere: Set<String> = []

    /// False: the filter needs more than a style sheet.
    mutating func read(domains: Substring, mark: Substring, selector: Substring) -> Bool {
        let selector = selector.trimmingCharacters(in: .whitespaces)
        guard mark == "##" || mark == "#@#", Self.isStyle(selector) else {
            return false
        }
        let domains = domains.lowercased().split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let named = domains.filter { !$0.hasPrefix("~") }
        guard mark == "##" else {
            named.forEach { exceptions.insert(selector, for: $0) }
            if named.isEmpty {
                exceptionsEverywhere.insert(selector)
            }
            return true
        }
        domains.filter { $0.hasPrefix("~") }.forEach { exceptions.insert(selector, for: String($0.dropFirst())) }
        named.forEach { specific.insert(selector, for: $0) }
        if named.isEmpty {
            if Self.isToken(selector) {
                tokens.insert(selector)
            } else {
                others.insert(selector)
            }
        }
        return true
    }

    mutating func merge(_ other: ElementFilter) {
        tokens.formUnion(other.tokens)
        others.formUnion(other.others)
        specific.merge(other.specific)
        exceptions.merge(other.exceptions)
        exceptionsEverywhere.formUnion(other.exceptionsEverywhere)
    }

    /// What to hide on `host` from the start; `isGeneric`: with what is hidden everywhere.
    func styleSheet(for host: FilterHosts.Host, isGeneric: Bool) -> String {
        let selectors = specific.texts(for: host).union(isGeneric ? others : [])
        return Self.styleSheet(selectors.subtracting(exceptions.texts(for: host)).subtracting(exceptionsEverywhere))
    }

    /// What to hide among `found`, the classes (“.ad”) and identifiers (“#ad”) of the page's elements.
    func styleSheet(for host: FilterHosts.Host, found: [String]) -> String {
        let selectors = tokens.intersection(found)
        guard !selectors.isEmpty else {
            return ""
        }
        return Self.styleSheet(selectors.subtracting(exceptions.texts(for: host)).subtracting(exceptionsEverywhere))
    }

    /// One rule each: an invalid selector only loses its own.
    private static func styleSheet(_ selectors: Set<String>) -> String {
        selectors.sorted().map { "\($0){display:none!important}" }.joined(separator: "\n")
    }

    /// Operators of uBlock Origin and AdGuard that no style sheet has.
    private static let operators = [
        ":has-text(", ":matches-", ":upward(", ":xpath(", ":remove(", ":style(", ":min-text-length(", ":others(", ":watch-attr(",
        ":-abp-", ":contains(", ":if(", ":if-not(", ":nth-ancestor(", ":shadow(", ":remove-attr(", ":remove-class(",
    ]

    private static func isStyle(_ selector: String) -> Bool {
        !selector.isEmpty && !selector.hasPrefix("+js(") && !selector.hasPrefix("^") && !selector.contains { "{}".contains($0) }
            && !selector.contains("/*") && !(selector.utf8.contains(UInt8(ascii: ":")) && operators.contains(where: selector.contains))
    }

    /// A class or an identifier alone.
    private static func isToken(_ selector: String) -> Bool {
        selector.utf8.count > 1 && (selector.hasPrefix(".") || selector.hasPrefix("#")) && selector.utf8.dropFirst().allSatisfy { byte in
            switch byte {
            case 0x30 ... 0x39, 0x41 ... 0x5A, 0x61 ... 0x7A, UInt8(ascii: "-"), UInt8(ascii: "_"): true
            default: false
            }
        }
    }
}
