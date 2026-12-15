import Foundation
import Synchronization

/// The blocklists of an engine that asks the app about each request (task 15.7): filters in uBlock Origin's syntax, from
/// every list together, since one list's exceptions are about the others' filters. Asked from any thread, while the request
/// waits.
public final nonisolated class ContentFilter: CompiledContentRules, Sendable {
    /// Filters read in each list, in their order.
    public let ruleCounts: [Int]
    private let domains: FilterDomains
    /// Domains of which only the images are blocked (trackers of e-mails).
    private let imageDomains: FilterDomains
    private let blocking: FilterSet
    private let allowing: FilterSet
    private let allowedPages: FilterSet
    private let elements: ElementFilter
    private let scriptlets: ScriptletFilter
    /// Pages where elements are shown again, all of them or those hidden everywhere.
    private let shownPages: FilterSet
    private let shownGenericPages: FilterSet

    /// `lists`: their texts; `trusted`: positions of those that may rewrite the pages' scripts and data.
    public init(lists: [Data], trusted: Set<Int> = []) {
        // Each list on its own, at the same time: pages wait for them at launch.
        let read = Mutex<[Int: (count: Int, reader: FilterListReader)]>([:])
        DispatchQueue.concurrentPerform(iterations: lists.count) { position in
            var reader = FilterListReader()
            let count = reader.read(lists[position], isTrusted: trusted.contains(position))
            read.withLock { $0[position] = (count, reader) }
        }
        let results = read.withLock { read in lists.indices.compactMap { read[$0] } }
        ruleCounts = results.map(\.count)
        var reader = FilterListReader()
        results.forEach { reader.merge($0.reader) }
        let rules = reader.finish()
        domains = reader.domains
        imageDomains = reader.imageDomains
        blocking = FilterSet(rules.filter { $0.effect == .block })
        allowing = FilterSet(rules.filter { $0.effect == .allow })
        allowedPages = FilterSet(rules.filter { $0.effect == .allowPage })
        elements = reader.elements
        scriptlets = reader.scriptlets
        shownPages = FilterSet(rules.filter { $0.effect == .showAll })
        shownGenericPages = FilterSet(rules.filter { $0.effect == .showGeneric })
    }

    public func blocks(_ request: ContentRequest) -> Bool {
        let asked = FilterRequest(request)
        guard !asked.host.isEmpty else {
            return false
        }
        let host = asked.address[asked.host]
        var isBlocked = domains.contains(host) || (asked.kind == .image && imageDomains.contains(host))
        for rule in blocking.candidates(for: asked) where !isBlocked || rule.isImportant {
            if rule.applies(to: asked) {
                if rule.isImportant {
                    return true
                }
                isBlocked = true
            }
        }
        guard isBlocked else {
            return false
        }
        return !allowing.matches(asked) && !allowedPages.matches(Self.page(request.documentURL))
    }

    /// Style sheet that hides elements of the document at `url`: among `found`, the classes and identifiers of its
    /// elements, or from the start (nil).
    public func styleSheet(for url: String, found: [String]?) -> String {
        let page = Self.page(url)
        guard !allowedPages.matches(page), !shownPages.matches(page) else {
            return ""
        }
        let isGeneric = !shownGenericPages.matches(page)
        guard let found else {
            return elements.styleSheet(for: page.hostName, isGeneric: isGeneric)
        }
        return isGeneric ? elements.styleSheet(for: page.hostName, found: found) : ""
    }

    /// Script for the documents of the website of `url`, before theirs and in their own world; nil without any scriptlet.
    public func script(for url: String) -> String? {
        let page = Self.page(url)
        let calls = scriptlets.calls(for: page.hostName)
        guard !calls.isEmpty, !allowedPages.matches(page), let host = page.hostName.domains.first else {
            return nil
        }
        return """
        (() => {
            if (location.hostname !== "\(host)") {
                return;
            }
            const calls = [\(calls.joined(separator: ",\n"))];
            \(Self.library)
        })();
        """
    }

    private static let library: String = {
        let bundle = MatchaCoreResources.bundle
        let url = bundle.url(forResource: "scriptlets", withExtension: "js", subdirectory: "Scriptlets")
            ?? bundle.url(forResource: "scriptlets", withExtension: "js")
        return url.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
    }()

    private static func page(_ url: String) -> FilterRequest {
        FilterRequest(ContentRequest(url: url, documentURL: url, kind: .document, isInMainFrame: true))
    }
}

/// Filters found by the address of a request.
private nonisolated struct FilterSet: Sendable {
    private let rules: [FilterRule]
    private let index: FilterIndex

    init(_ rules: [FilterRule]) {
        self.rules = rules
        var index = FilterIndex()
        for (position, rule) in rules.enumerated() {
            switch rule.address {
            case let .pattern(pattern): index.insert(position, texts: pattern.requiredTexts)
            case let .expression(expression): index.insert(position, texts: FilterIndex.requiredTexts(in: expression.pattern))
            }
        }
        self.index = index
    }

    func candidates(for request: FilterRequest) -> some Sequence<FilterRule> {
        index.candidates(for: request.address).lazy.map { rules[$0] }
    }

    func matches(_ request: FilterRequest) -> Bool {
        candidates(for: request).contains { $0.applies(to: request) }
    }
}
