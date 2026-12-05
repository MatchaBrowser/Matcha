/// Finds the few rules that may match an address, among tens of thousands: each rule is filed under four characters in a
/// row that any address it matches must hold. Pure type.
nonisolated struct FilterIndex: Sendable {
    private static let length = 4

    private var rulesByGram: [UInt32: [Int]] = [:]
    /// Rules without such characters: candidates for every address.
    private var others: [Int] = []

    /// Files rule `index` under the rarest characters so far of `texts`, which every address it matches holds.
    mutating func insert(_ index: Int, texts: [[UInt8]]) {
        let grams = texts.flatMap { Self.grams(of: $0) }
        if let rarest = grams.min(by: { rulesByGram[$0, default: []].count < rulesByGram[$1, default: []].count }) {
            rulesByGram[rarest, default: []].append(index)
        } else {
            others.append(index)
        }
    }

    func candidates(for address: [UInt8]) -> [Int] {
        var found = others
        for gram in Set(Self.grams(of: address)) {
            found += rulesByGram[gram] ?? []
        }
        return found
    }

    private static func grams(of text: [UInt8]) -> [UInt32] {
        guard text.count >= length else {
            return []
        }
        return (0 ... text.count - length).map { start in
            text[start ..< start + length].reduce(0) { $0 << 8 | UInt32(lowercased($1)) }
        }
    }

    private static func lowercased(_ byte: UInt8) -> UInt8 {
        (0x41 ... 0x5A).contains(byte) ? byte + 0x20 : byte
    }

    /// The plain texts every address matching `pattern` (a regular expression) holds; what is optional, repeated or a
    /// choice is left out.
    static func requiredTexts(in pattern: String) -> [[UInt8]] {
        var texts: [[UInt8]] = []
        var text: [UInt8] = []
        func end() {
            texts.append(text)
            text = []
        }
        var bytes = Array(pattern.utf8)[...]
        while let byte = bytes.popFirst() {
            switch Character(UnicodeScalar(byte)) {
            case "\\":
                // An escaped letter or digit is a class (`\d`), anything else itself.
                guard let escaped = bytes.popFirst(), !isAlphanumeric(escaped) else {
                    end()
                    continue
                }
                text.append(escaped)
            case "[":
                end()
                skipClass(&bytes)
            case "(":
                end()
                skipGroup(&bytes)
            case "*", "?", "{":
                // The character before may be absent.
                _ = text.popLast()
                end()
                if byte == UInt8(ascii: "{") {
                    bytes = bytes.drop { $0 != UInt8(ascii: "}") }.dropFirst()
                }
            case "+", ".", "^", "$":
                end()
            case "|":
                return []
            default:
                text.append(byte)
            }
        }
        end()
        return texts.filter { !$0.isEmpty }
    }

    private static func isAlphanumeric(_ byte: UInt8) -> Bool {
        (0x30 ... 0x39).contains(byte) || (0x61 ... 0x7A).contains(lowercased(byte))
    }

    private static func skipClass(_ bytes: inout ArraySlice<UInt8>) {
        while let byte = bytes.popFirst(), byte != UInt8(ascii: "]") {
            if byte == UInt8(ascii: "\\") {
                _ = bytes.popFirst()
            }
        }
    }

    private static func skipGroup(_ bytes: inout ArraySlice<UInt8>) {
        while let byte = bytes.popFirst(), byte != UInt8(ascii: ")") {
            switch byte {
            case UInt8(ascii: "\\"): _ = bytes.popFirst()
            case UInt8(ascii: "["): skipClass(&bytes)
            case UInt8(ascii: "("): skipGroup(&bytes)
            default: break
            }
        }
    }
}
