import Foundation
import MatchaCore
import OSLog

/// Where a profile's websites may keep storage: CEF erases the storage of one key at a time, and can't list them. Each
/// document shown gives its own (a frame's depends on the website around it); they are kept in the profile's folder, next
/// to the storage itself, and go with it.
@MainActor
final class CEFStorageKeys {
    private static let maximumFileSize = 8 << 20

    /// Every key met since the launch, and those of the file.
    private(set) var keys: Set<String> = []
    /// Those the file holds.
    private var saved: Set<String> = []
    /// nil: in memory only.
    private let file: URL?

    init(folder: URL?) {
        file = folder?.appendingPathComponent("MatchaStorageKeys.txt")
        guard let file, let handle = try? FileHandle(forReadingFrom: file) else {
            return
        }
        defer { try? handle.close() }
        // Beyond the ceiling, the rest is left out: a key comes back with its website's next page.
        let data = (try? handle.read(upToCount: Self.maximumFileSize)) ?? Data()
        // swiftlint:disable:next optional_data_string_conversion
        saved = Set(String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init))
        keys = saved
    }

    func insert(_ key: String) {
        // Only websites: `data:` and `about:` have no storage.
        guard key.hasPrefix("http"), !key.contains("\n") else {
            return
        }
        keys.insert(key)
        guard saved.insert(key).inserted, let file else {
            return
        }
        if let handle = try? FileHandle(forWritingTo: file) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data((key + "\n").utf8))
        } else {
            save()
        }
    }

    /// Their storage is erased: the file no longer tells that these websites were visited. They stay known until the app
    /// quits, since a page still open can store again.
    func forget(_ erased: Set<String>) {
        saved.subtract(erased)
        save()
    }

    private func save() {
        guard let file else {
            return
        }
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(saved.sorted().map { $0 + "\n" }.joined().utf8).write(to: file, options: .atomic)
        } catch {
            Logger.cef.error("Storage keys not saved: \(error.logSummary, privacy: .public)")
        }
    }

    /// The address part of a key: “https://frame.com/^0https://top.com” is frame.com's storage inside top.com.
    nonisolated static func host(of key: String) -> String {
        URL(string: String(key.prefix { $0 != "^" }))?.host() ?? ""
    }
}
