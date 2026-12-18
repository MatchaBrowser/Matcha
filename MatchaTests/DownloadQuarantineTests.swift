import CoreServices
import Foundation
@testable import Matcha
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import Testing

/// Quarantine properties of downloaded files (task 5.1). The real behavior (attribute of the file
/// written by WebKit) is checked by `DownloadIntegrationTests` and the UI test.
struct DownloadQuarantineTests {
    private static let agent = kLSQuarantineAgentNameKey as String
    private static let type = kLSQuarantineTypeKey as String
    private static let dataURL = kLSQuarantineDataURLKey as String
    private static let originURL = kLSQuarantineOriginURLKey as String
    private static let bundle = kLSQuarantineAgentBundleIdentifierKey as String

    @Test func `properties name the app, the file and its page`() {
        let properties = DownloadQuarantine.properties(
            sourceURL: URL(string: "https://cdn.example.com/app.dmg?token=1"),
            pageURL: URL(string: "https://example.com/telecharger"),
            agentName: "Matcha",
            bundleIdentifier: "com.matchabrowser.matcha",
        )
        #expect(properties[Self.agent] as? String == "Matcha")
        #expect(properties[Self.bundle] as? String == "com.matchabrowser.matcha")
        #expect(properties[Self.type] as? String == kLSQuarantineTypeWebDownload as String)
        #expect(properties[Self.dataURL] as? URL == URL(string: "https://cdn.example.com/app.dmg?token=1"))
        #expect(properties[Self.originURL] as? URL == URL(string: "https://example.com/telecharger"))
    }

    @Test func `only web addresses are recorded, without credentials`() {
        #expect(DownloadQuarantine
            .recordedURL(URL(string: "https://moi:secret@example.com/a.zip")) == URL(string: "https://example.com/a.zip"))
        #expect(DownloadQuarantine.recordedURL(URL(string: "HTTP://example.com/a.zip")) != nil)
        #expect(DownloadQuarantine.recordedURL(URL(string: "data:application/zip;base64,UEsDBA==")) == nil)
        #expect(DownloadQuarantine.recordedURL(URL(string: "blob:https://example.com/0f3e")) == nil)
        #expect(DownloadQuarantine.recordedURL(URL(fileURLWithPath: "/usr/share/a.bin")) == nil)
        #expect(DownloadQuarantine.recordedURL(nil) == nil)
    }

    /// Outside the sandbox, nothing quarantines a file by itself: Matcha does, once, and never rewrites it.
    @Test func `a file is quarantined once`() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("Quarantine-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appendingPathComponent("fichier.bin")
        try Data("abc".utf8).write(to: file)

        #expect(DownloadQuarantine.currentProperties(of: file) == nil)
        #expect(DownloadQuarantine.ensure(on: file, properties: [Self.agent: DownloadQuarantine.agentName]) == .added)
        #expect(DownloadQuarantine.ensure(on: file, properties: [Self.agent: "Autre"]) == .alreadyQuarantined)
        #expect(DownloadQuarantine.currentProperties(of: file)?[Self.agent] as? String == DownloadQuarantine.agentName)
    }

    /// WebKit's network process names itself on some versions of macOS (seen on the CI).
    @Test func `a quarantine that names another program names Matcha instead`() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("Quarantine-\(UUID().uuidString).bin")
        try Data("abc".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        var target = file
        var values = URLResourceValues()
        values.quarantineProperties = [Self.agent: "com.apple.WebKit.Networking"]
        try target.setResourceValues(values)
        #expect(DownloadQuarantine.currentProperties(of: file)?[Self.agent] as? String == "com.apple.WebKit.Networking")

        #expect(DownloadQuarantine.ensure(on: file, properties: [Self.agent: DownloadQuarantine.agentName]) == .added)
        #expect(DownloadQuarantine.currentProperties(of: file)?[Self.agent] as? String == DownloadQuarantine.agentName)
    }

    @Test func `a missing file cannot be quarantined`() {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("absent-\(UUID().uuidString).bin")
        #expect(DownloadQuarantine.ensure(on: file, properties: [Self.agent: "Matcha"]) == .failed)
    }
}
