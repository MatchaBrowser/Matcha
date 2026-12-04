import Foundation
import MatchaCore
import Testing

/// Website data kept per engine (task 15.0): one folder per engine, one per profile inside.
struct EngineDataFoldersTests {
    private let support = FileManager.default.temporaryDirectory.appendingPathComponent("EngineDataFoldersTests-\(UUID().uuidString)")

    @Test func `each engine and each profile has its own folder`() {
        defer { try? FileManager.default.removeItem(at: support) }
        let cef = EngineDataFolders(engine: "CEF", applicationSupport: support)
        let other = EngineDataFolders(engine: "Gecko", applicationSupport: support)
        let id = UUID()
        #expect(cef.root.lastPathComponent == "CEF")
        #expect(cef.profile(id).path.hasPrefix(cef.root.path))
        #expect(cef.profile(id) != other.profile(id))
        #expect(cef.profile(id) != cef.profile(UUID()))
    }

    @Test func `the stored profiles are the folders found, and go when removed`() throws {
        defer { try? FileManager.default.removeItem(at: support) }
        let folders = EngineDataFolders(engine: "CEF", applicationSupport: support)
        #expect(folders.storedProfileIDs().isEmpty)
        let first = UUID()
        let second = UUID()
        for id in [first, second] {
            try FileManager.default.createDirectory(at: folders.profile(id), withIntermediateDirectories: true)
        }
        let stray = folders.profile(first).deletingLastPathComponent().appendingPathComponent("notes.txt")
        try Data().write(to: stray)
        #expect(Set(folders.storedProfileIDs()) == [first, second])

        try folders.removeProfile(first)
        try folders.removeProfile(UUID())
        #expect(folders.storedProfileIDs() == [second])
    }
}
