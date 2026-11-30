import Foundation
import MatchaCore
import MatchaShared
import Testing

// Fake sources for the command bar.

/// Address `about:blank?<name>`: WebKit keeps it as is, without any network access.
public nonisolated func blankPage(_ name: String) -> URL {
    testURL("about:blank?\(name)")
}

/// Fake history: returns `entries` and records each read.
@MainActor
public final class FakeHistory: HistorySource {
    public var entries: [HistoryEntry]
    public private(set) var requests: [(text: String, limit: Int)] = []

    public init(entries: [HistoryEntry] = []) {
        self.entries = entries
    }

    public func entries(matching query: CommandQuery, limit: Int) async -> [HistoryEntry] {
        requests.append((query.text, limit))
        return entries
    }
}

/// History that answers only on `resume(with:)`: a slow read of a large history.
@MainActor
public final class HeldHistory: HistorySource {
    public init() {}

    private var waiting: [CheckedContinuation<[HistoryEntry], Never>] = []

    public var isWaiting: Bool {
        !waiting.isEmpty
    }

    public func entries(matching _: CommandQuery, limit _: Int) async -> [HistoryEntry] {
        await withCheckedContinuation { waiting.append($0) }
    }

    public func resume(with entries: [HistoryEntry]) {
        waiting.forEach { $0.resume(returning: entries) }
        waiting = []
    }
}

/// Fake suggestion engine: records each requested text and answers `responses[text]` (otherwise
/// nothing), or throws `error`. A text in `suspended` waits for `resume(_:with:)`.
@MainActor
public final class FakeSuggestionEngine {
    public init() {}

    public private(set) var requests: [String] = []
    /// Engine asked for each request.
    public private(set) var engines: [SearchEngine] = []
    public var responses: [String: [String]] = [:]
    public var error: (any Error)?
    public var suspended: Set<String> = []
    private var waiting: [String: CheckedContinuation<[String], Never>] = [:]

    public func fetch(_ text: String, _ engine: SearchEngine) async throws -> [String] {
        requests.append(text)
        engines.append(engine)
        if let error {
            throw error
        }
        if suspended.contains(text) {
            return await withCheckedContinuation { waiting[text] = $0 }
        }
        return responses[text] ?? []
    }

    public func isWaiting(for text: String) -> Bool {
        waiting[text] != nil
    }

    public func resume(_ text: String, with suggestions: [String]) {
        waiting.removeValue(forKey: text)?.resume(returning: suggestions)
    }

    /// Releases the requests still pending (end of test).
    public func resumeAll() {
        for text in waiting.keys {
            resume(text, with: [])
        }
    }

    /// Source plugged into this engine; `sleep` nil: the real 150 ms wait.
    public func provider(sleep: SearchSuggestionsProvider.Sleep? = { _ in }) -> SearchSuggestionsProvider {
        let fetch: SearchSuggestionsProvider.Fetch = { [self] text, engine in try await self.fetch(text, engine) }
        guard let sleep else {
            return SearchSuggestionsProvider(fetch: fetch)
        }
        return SearchSuggestionsProvider(fetch: fetch, sleep: sleep)
    }
}

/// Fake sleep: records each requested duration, then returns immediately or throws `error`.
@MainActor
public final class FakeSleep {
    public init() {}

    public private(set) var durations: [Duration] = []
    public var error: (any Error)?

    public func sleep(_ duration: Duration) async throws {
        durations.append(duration)
        if let error {
            throw error
        }
    }
}

/// Fake sleep that lasts until `open()`; a task cancelled in the meantime then throws `CancellationError`.
@MainActor
public final class GatedSleep {
    public init() {}

    private var waiting: [CheckedContinuation<Void, Never>] = []

    public var waitingCount: Int {
        waiting.count
    }

    public func sleep(_: Duration) async throws {
        await withCheckedContinuation { waiting.append($0) }
        try Task.checkCancellation()
    }

    public func open() {
        let released = waiting
        waiting = []
        released.forEach { $0.resume() }
    }
}
