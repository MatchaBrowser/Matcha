import Foundation
import OSLog

/// A download as the list keeps it from one launch to the next: only those of regular windows, never those of
/// private windows. Neither the requested address nor the originating page. Pure type.
public nonisolated struct SavedDownload: Codable, Equatable, Sendable {
    public enum Outcome: String, Codable, Sendable {
        case finished
        case failed
        case cancelled
        /// In progress when the app was quit (its partial file is deleted).
        case interrupted
    }

    public var id: UUID
    public var fileName: String
    public var fileURL: URL?
    public var outcome: Outcome
    /// Size of the written file, or received part.
    public var byteCount: Int64
    /// Reason for a failure, in the user's language at the time of the failure.
    public var failureReason: String?

    public init(
        id: UUID,
        fileName: String,
        fileURL: URL? = nil,
        outcome: Outcome,
        byteCount: Int64,
        failureReason: String? = nil,
    ) {
        self.id = id
        self.fileName = fileName
        self.fileURL = fileURL
        self.outcome = outcome
        self.byteCount = byteCount
        self.failureReason = failureReason
    }
}

/// Downloads list kept in the app's settings (`downloadsList`, JSON), from newest to oldest, until the user clears
/// it (“Clear”).
public nonisolated enum SavedDownloadList {
    public static let defaultsKey = "downloadsList"
    /// The oldest ones beyond this are no longer kept.
    public static let limit = 100

    /// Saved list; empty if nothing is saved or if the value is unreadable. Read entry by entry: an unreadable one is
    /// dropped alone (audit R4).
    public static func load(from defaults: UserDefaults) -> [SavedDownload] {
        guard let data = defaults.data(forKey: defaultsKey) else {
            return []
        }
        do {
            return try JSONDecoder().decode([Lenient<SavedDownload>].self, from: data).compactMap(\.value)
        } catch {
            Logger.downloads.error("Unreadable downloads list: \(error.logSummary, privacy: .public)")
            return []
        }
    }

    /// Saves `downloads` (the first `limit`); an empty list removes the value.
    public static func save(_ downloads: [SavedDownload], to defaults: UserDefaults) {
        guard !downloads.isEmpty else {
            defaults.removeObject(forKey: defaultsKey)
            return
        }
        do {
            try defaults.set(JSONEncoder().encode(Array(downloads.prefix(limit))), forKey: defaultsKey)
        } catch {
            Logger.downloads.error("Downloads list not saved: \(error.logSummary, privacy: .public)")
        }
    }
}
