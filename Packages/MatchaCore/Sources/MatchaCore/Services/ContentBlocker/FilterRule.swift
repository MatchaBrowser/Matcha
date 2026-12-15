import Foundation

/// A filter about requests, read from a line of a list (uBlock Origin's syntax). Filters that do something else than
/// blocking a request or allowing it (redirecting it, changing its answer…) are left out, as are those with an option that
/// isn't known.
nonisolated struct FilterRule: Sendable {
    enum Address: Sendable {
        case pattern(FilterPattern)
        case expression(NSRegularExpression)
    }

    /// What it does to the requests it matches.
    enum Effect: Sendable {
        case block, allow
        /// Allows every request of the pages it matches.
        case allowPage
        /// Shows again, on the pages it matches, the elements hidden everywhere (`generichide`) or all of them.
        case showGeneric, showAll
    }

    let address: Address
    private(set) var effect: Effect
    /// Blocks even what another filter allows.
    private(set) var isImportant = false
    /// Cancels the same filter without this option.
    private(set) var isCancellation = false
    /// The filter and its options, without `badfilter`.
    let identity: String
    private var kinds: Set<ContentRequest.Kind>?
    private var excludedKinds: Set<ContentRequest.Kind> = []
    private var thirdParty: Bool?
    private var documents = FilterHosts()
    private var excludedDocuments = FilterHosts()
    private var targets = FilterHosts()
    private var excludedTargets = FilterHosts()

    init?(line: Substring) {
        let isException = line.hasPrefix("@@")
        let filter = isException ? line.dropFirst(2) : line
        effect = isException ? .allow : .block
        var pattern = filter
        var options: [Substring] = []
        if let dollar = filter.lastIndex(of: "$"), !(filter.hasPrefix("/") && filter.hasSuffix("/")) {
            pattern = filter[..<dollar]
            options = filter[filter.index(after: dollar)...].split(separator: ",")
        }
        identity = "\(isException)\(pattern)$\(options.filter { $0 != "badfilter" }.sorted().joined(separator: ","))"
        if pattern.count > 2, pattern.hasPrefix("/"), pattern.hasSuffix("/") {
            let options: NSRegularExpression.Options = options.contains("match-case") ? [] : .caseInsensitive
            guard let expression = try? NSRegularExpression(pattern: String(pattern.dropFirst().dropLast()), options: options) else {
                return nil
            }
            address = .expression(expression)
        } else {
            address = .pattern(FilterPattern(pattern))
        }
        for option in options {
            guard read(option) else {
                return nil
            }
        }
        // Only about what isn't asked (main documents, new windows).
        if kinds?.isEmpty == true, effect == .block || effect == .allow {
            return nil
        }
    }

    func applies(to request: FilterRequest) -> Bool {
        kinds?.contains(request.kind) != false && !excludedKinds.contains(request.kind)
            && (thirdParty == nil || thirdParty == request.isThirdParty)
            && (documents.isEmpty || documents.contains(request.documentHost))
            && (excludedDocuments.isEmpty || !excludedDocuments.contains(request.documentHost))
            && (targets.isEmpty || targets.contains(request.hostName))
            && (excludedTargets.isEmpty || !excludedTargets.contains(request.hostName))
            && matches(request)
    }

    private func matches(_ request: FilterRequest) -> Bool {
        switch address {
        case let .pattern(pattern):
            return pattern.matches(request.address, host: request.host)
        case let .expression(expression):
            let range = NSRange(request.url.startIndex..., in: request.url)
            return expression.firstMatch(in: request.url, range: range) != nil
        }
    }

    /// False: the filter can't be followed.
    private mutating func read(_ option: Substring) -> Bool {
        let parts = option.split(separator: "=", maxSplits: 1)
        let isNegated = option.hasPrefix("~")
        let name = String((parts.first ?? "").drop { $0 == "~" })
        switch name {
        case "domain", "from": return read(parts, into: \.documents, excluded: \.excludedDocuments)
        case "to": return read(parts, into: \.targets, excluded: \.excludedTargets)
        case "denyallow": return read(parts, into: \.excludedTargets, excluded: \.targets)
        case "third-party", "3p", "strict3p": thirdParty = !isNegated
        case "first-party", "1p", "strict1p": thirdParty = isNegated
        default: return parts.count == 1 && (readEffect(name) || readKind(name, isNegated: isNegated))
        }
        return true
    }

    private mutating func readEffect(_ name: String) -> Bool {
        switch name {
        case "important": isImportant = true
        case "badfilter": isCancellation = true
        case "document", "doc":
            if effect == .allow {
                effect = .allowPage
            } else {
                kinds = kinds ?? []
            }
        case "generichide", "ghide": effect = .showGeneric
        case "elemhide", "ehide": effect = .showAll
        default: return Self.neutral.contains(name)
        }
        return true
    }

    private mutating func readKind(_ name: String, isNegated: Bool) -> Bool {
        if Self.unasked.contains(name) {
            kinds = kinds ?? []
            return true
        }
        guard let kind = Self.kinds[name] else {
            return false
        }
        if isNegated {
            excludedKinds.insert(kind)
        } else {
            kinds = (kinds ?? []).union([kind])
        }
        return true
    }

    /// `match-case` is read with the address.
    private static let neutral: Set<String> = ["match-case", "_", "all"]
    /// What the app isn't asked about.
    private static let unasked: Set<String> = [
        "popup", "popunder", "websocket", "webrtc", "inline-script", "inline-font", "specifichide", "shide", "genericblock",
    ]

    private mutating func read(
        _ parts: [Substring],
        into named: WritableKeyPath<Self, FilterHosts>,
        excluded: WritableKeyPath<Self, FilterHosts>,
    ) -> Bool {
        guard parts.count == 2, !parts[1].contains("/") else {
            return false
        }
        for host in parts[1].lowercased().split(separator: "|") {
            if host.hasPrefix("~") {
                self[keyPath: excluded].insert(String(host.dropFirst()))
            } else {
                self[keyPath: named].insert(String(host))
            }
        }
        return true
    }

    private static let kinds: [String: ContentRequest.Kind] = [
        "script": .script, "image": .image, "stylesheet": .styleSheet, "css": .styleSheet, "font": .font, "media": .media,
        "xmlhttprequest": .fetch, "xhr": .fetch, "subdocument": .document, "frame": .document, "ping": .ping, "beacon": .ping,
        "object": .other, "other": .other,
    ]
}
