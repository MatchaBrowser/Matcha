import Foundation
import OSLog

/// The blocklists downloaded from their authors, kept in a folder.
public nonisolated struct FilterListStore: Sendable {
    /// A list on the Mac.
    public struct Saved: Sendable {
        public let list: FilterList
        public let text: Data
        public let date: Date
    }

    /// Largest accepted list (the largest is 17 MB).
    static let maximumSize = 40_000_000
    /// Age from which a list is asked again.
    static let maximumAge: TimeInterval = 12 * 3600

    let directory: URL
    var lists = FilterList.all
    /// Answer to a request, read with a ceiling (TR2).
    var load: @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse?) = Self.download

    public init(directory: URL) {
        self.directory = directory
    }

    @concurrent
    public func saved() async -> [Saved] {
        lists.compactMap { list in
            guard let date = date(of: list), let text = try? Data(contentsOf: file(of: list), options: .mappedIfSafe) else {
                return nil
            }
            return Saved(list: list, text: text, date: date)
        }
    }

    /// Downloads the missing lists and the old ones; true if one changed.
    @concurrent
    public func refresh(now: Date = .now) async -> Bool {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return await withTaskGroup(of: Bool.self) { group in
            for list in lists where date(of: list).map({ now.timeIntervalSince($0) > Self.maximumAge }) ?? true {
                group.addTask { await refresh(list, now: now) }
            }
            return await group.contains(true)
        }
    }

    private func refresh(_ list: FilterList, now: Date) async -> Bool {
        guard let url = URL(string: list.address) else {
            return false
        }
        var request = URLRequest(url: url)
        if let date = date(of: list) {
            request.setValue(Self.header(date), forHTTPHeaderField: "If-Modified-Since")
        }
        do {
            let (text, response) = try await load(request)
            if response?.statusCode == 304 {
                try FileManager.default.setAttributes([.modificationDate: now], ofItemAtPath: file(of: list).path)
                return false
            }
            // Not the page of a Wi-Fi portal, say.
            guard response?.statusCode == 200, let first = text.first, "![".utf8.contains(first) else {
                Logger.contentBlocker.notice("List “\(list.identifier, privacy: .public)”: unexpected answer")
                return false
            }
            try text.write(to: file(of: list), options: .atomic)
            return true
        } catch {
            Logger.contentBlocker.notice("List “\(list.identifier, privacy: .public)” not updated: \(error.logSummary, privacy: .public)")
            return false
        }
    }

    private func file(of list: FilterList) -> URL {
        directory.appendingPathComponent("\(list.identifier).txt")
    }

    private func date(of list: FilterList) -> Date? {
        try? FileManager.default.attributesOfItem(atPath: file(of: list).path)[.modificationDate] as? Date
    }

    private static func header(_ date: Date) -> String {
        date.formatted(Date.VerbatimFormatStyle(
            format: """
            \(weekday: .abbreviated), \(day: .twoDigits) \(month: .abbreviated) \(year: .defaultDigits) \
            \(hour: .twoDigits(clock: .twentyFourHour, hourCycle: .zeroBased)):\(minute: .twoDigits):\(second: .twoDigits) GMT
            """,
            locale: Locale(identifier: "en_US_POSIX"),
            timeZone: .gmt,
            calendar: Calendar(identifier: .gregorian),
        ))
    }

    /// Without cookies or cache, as the icons' downloads.
    private static func download(_ request: URLRequest) async throws -> (Data, HTTPURLResponse?) {
        let configuration = FaviconService.makeConfiguration()
        configuration.timeoutIntervalForRequest = 30
        configuration.timeoutIntervalForResource = 300
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        let (bytes, response) = try await session.bytes(for: request)
        let text = try await BoundedRead.data(of: bytes, expectedLength: response.expectedContentLength, limit: maximumSize)
        return (text, response as? HTTPURLResponse)
    }
}
