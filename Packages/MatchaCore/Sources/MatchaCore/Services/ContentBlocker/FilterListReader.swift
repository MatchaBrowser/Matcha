import Foundation

/// Reads blocklists line by line (uBlock Origin's syntax). Pure type.
nonisolated struct FilterListReader {
    private(set) var domains = FilterDomains()
    private(set) var imageDomains = FilterDomains()
    private(set) var elements = ElementFilter()
    private(set) var scriptlets = ScriptletFilter()
    private var rules: [FilterRule] = []
    private var cancelled: Set<String> = []
    /// Whether each `!#if` around the line holds.
    private var conditions: [Bool] = []

    private var isTrusted = false

    /// Returns how many filters were read; `isTrusted`: the list may rewrite the pages' scripts and data.
    mutating func read(_ list: Data, isTrusted: Bool = false) -> Int {
        conditions = []
        self.isTrusted = isTrusted
        return Array(list).split(whereSeparator: { $0 == 0x0A || $0 == 0x0D }).count { read(line: $0) }
    }

    /// What another list holds.
    mutating func merge(_ other: FilterListReader) {
        domains.merge(other.domains)
        imageDomains.merge(other.imageDomains)
        elements.merge(other.elements)
        scriptlets.merge(other.scriptlets)
        rules += other.rules
        cancelled.formUnion(other.cancelled)
    }

    /// The filters that aren't whole domains, without the cancelled ones (`badfilter`), which can be in any list.
    mutating func finish() -> [FilterRule] {
        for identity in cancelled where identity.hasPrefix("false||") && identity.hasSuffix("^$") {
            domains.remove(identity.dropFirst(7).dropLast(2).utf8)
        }
        return rules.filter { !cancelled.contains($0.identity) }
    }

    private mutating func read(line: ArraySlice<UInt8>) -> Bool {
        if line.first == UInt8(ascii: "!") {
            readDirective(line)
            return false
        }
        guard !conditions.contains(false) else {
            return false
        }
        if line.starts(with: "||".utf8), line.last == UInt8(ascii: "^"), Self.isDomain(line.dropFirst(2).dropLast()) {
            domains.insert(line.dropFirst(2).dropLast())
            return true
        }
        let image = "$image".utf8
        if line.suffix(image.count).elementsEqual(image), Self.isDomain(line.dropLast(image.count)), line.contains(UInt8(ascii: ".")) {
            imageDomains.insert(line.dropLast(image.count))
            return true
        }
        guard let text = String(bytes: line, encoding: .utf8)?.trimmingCharacters(in: .whitespaces), text.count > 2,
              !text.hasPrefix("[")
        else {
            return false
        }
        if let mark = Self.elementMark(in: text) {
            return read(domains: text[..<mark.lowerBound], mark: text[mark], selector: text[mark.upperBound...])
        }
        guard !text.hasPrefix("#"), let rule = FilterRule(line: text[...]) else {
            return false
        }
        if rule.isCancellation {
            cancelled.insert(rule.identity)
        } else {
            rules.append(rule)
        }
        return true
    }

    private mutating func read(domains: Substring, mark: Substring, selector: Substring) -> Bool {
        guard selector.hasPrefix("+js("), selector.hasSuffix(")") else {
            return elements.read(domains: domains, mark: mark, selector: selector)
        }
        let call = selector.dropFirst(4).dropLast()
        return scriptlets.read(domains: domains, isException: mark.contains("@"), call: call, isTrusted: isTrusted)
    }

    private mutating func readDirective(_ line: ArraySlice<UInt8>) {
        guard line.starts(with: "!#".utf8), let text = String(bytes: line, encoding: .utf8) else {
            return
        }
        if text.hasPrefix("!#if ") {
            conditions.append(Self.holds(text.dropFirst(5)))
        } else if text.hasPrefix("!#else"), let last = conditions.popLast() {
            conditions.append(!last)
        } else if text.hasPrefix("!#endif") {
            _ = conditions.popLast()
        }
    }

    /// “env_chromium && !env_mobile”.
    private static func holds(_ condition: Substring) -> Bool {
        condition.components(separatedBy: "||").contains { choice in
            choice.components(separatedBy: "&&").allSatisfy { term in
                let name = term.trimmingCharacters(in: CharacterSet(charactersIn: " ()"))
                return name.hasPrefix("!") ? !known.contains(String(name.dropFirst())) : known.contains(name)
            }
        }
    }

    private static let known: Set<String> = ["env_chromium", "ext_ublock", "true"]

    /// “##”, “#@#”, “#?#”, “#$#”…: between the websites and what is about their elements.
    private static func elementMark(in text: String) -> Range<String.Index>? {
        var rest = text.utf8[...]
        while let start = rest.firstIndex(of: UInt8(ascii: "#")) {
            rest = rest[rest.index(after: start)...]
            let end = rest.firstIndex { !"@$?%".utf8.contains($0) } ?? rest.endIndex
            if end < rest.endIndex, rest[end] == UInt8(ascii: "#") {
                return start ..< rest.index(after: end)
            }
        }
        return nil
    }

    private static func isDomain(_ bytes: ArraySlice<UInt8>) -> Bool {
        !bytes.isEmpty && bytes.allSatisfy { byte in
            switch byte {
            case 0x30 ... 0x39, 0x61 ... 0x7A, UInt8(ascii: "."), UInt8(ascii: "-"), UInt8(ascii: "_"): true
            default: false
            }
        }
    }
}
