import Foundation

/// The address part of a filter (uBlock Origin's syntax): `||` starts at a domain, `|` at either end of the address, `*` is
/// anything and `^` a separator or the end. Pure type.
nonisolated struct FilterPattern: Sendable {
    private enum Start {
        case anywhere, address, domain
    }

    private let start: Start
    private let endsAddress: Bool
    /// Lowercased, with its `*` and `^`.
    private let text: [UInt8]

    init(_ pattern: Substring) {
        var rest = pattern.utf8
        if pattern.hasPrefix("||") {
            start = .domain
            rest = rest.dropFirst(2)
        } else if pattern.hasPrefix("|") {
            start = .address
            rest = rest.dropFirst()
        } else {
            start = .anywhere
        }
        endsAddress = rest.last == UInt8(ascii: "|")
        text = rest.dropLast(endsAddress ? 1 : 0).map(Self.lowercased)
    }

    /// Plain texts of every address it matches (`FilterIndex`).
    var requiredTexts: [[UInt8]] {
        text.split { $0 == Self.wildcard || $0 == Self.separator }.map(Array.init)
    }

    /// `address`: lowercased; `host`: where its host is.
    func matches(_ address: [UInt8], host: Range<Int>) -> Bool {
        switch start {
        case .anywhere:
            matches(address, from: 0, isFixed: false)
        case .address:
            matches(address, from: 0, isFixed: true)
        case .domain:
            host.contains { position in
                (position == host.lowerBound || address[position - 1] == UInt8(ascii: "."))
                    && matches(address, from: position, isFixed: true)
            }
        }
    }

    /// The texts between the wildcards, one after the other; the first one right at `position` if `isFixed`.
    private func matches(_ address: [UInt8], from position: Int, isFixed: Bool) -> Bool {
        var position = position
        var isFixed = isFixed
        var part = 0
        while true {
            let end = text[part...].firstIndex(of: Self.wildcard) ?? text.count
            let isLast = end == text.count
            var found: Int?
            for candidate in position ... (isFixed ? position : max(position, address.count)) {
                if let stop = self.end(of: part ..< end, in: address, at: candidate), !isLast || !endsAddress || stop == address.count {
                    found = stop
                    break
                }
            }
            guard let found else {
                return false
            }
            if isLast {
                return true
            }
            position = found
            part = end + 1
            isFixed = false
        }
    }

    /// Where the text of `part` ends in `address` if it is at `position`.
    private func end(of part: Range<Int>, in address: [UInt8], at position: Int) -> Int? {
        var position = position
        for byte in text[part] {
            if byte == Self.separator {
                if position == address.count {
                    continue
                }
                guard Self.isSeparator(address[position]) else {
                    return nil
                }
            } else if position >= address.count || address[position] != byte {
                return nil
            }
            position += 1
        }
        return position
    }

    private static let wildcard = UInt8(ascii: "*")
    private static let separator = UInt8(ascii: "^")

    static func lowercased(_ byte: UInt8) -> UInt8 {
        (0x41 ... 0x5A).contains(byte) ? byte + 0x20 : byte
    }

    private static func isSeparator(_ byte: UInt8) -> Bool {
        switch byte {
        case 0x30 ... 0x39, 0x41 ... 0x5A, 0x61 ... 0x7A, 0x80...: false
        default: !"_-.%".utf8.contains(byte)
        }
    }
}
