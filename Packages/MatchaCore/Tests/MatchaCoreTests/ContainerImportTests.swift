import Foundation
@testable import MatchaCore
import Testing

/// The data of the versions that ran in the sandbox, brought outside it (task 16.7).
final class ContainerImportTests {
    private let root = FileManager.default.temporaryDirectory.appending(path: "ContainerImport-\(UUID().uuidString)")
    private let identifier = "com.example.app"
    private let profile = "1c1b26b1-54f0-4420-8bf2-881de6b0cbfa"

    private var container: URL {
        root.appending(path: "Containers/\(identifier)/Data/Library")
    }

    private var importer: ContainerImport {
        ContainerImport(container: container, library: root, bundleIdentifier: identifier)
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    private func write(_ text: String, to path: String) throws {
        let file = root.appending(path: path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
    }

    private func read(_ path: String) -> String? {
        try? String(contentsOf: root.appending(path: path), encoding: .utf8)
    }

    /// A container with a bit of everything.
    private func fillContainer() throws {
        let data = "Containers/\(identifier)/Data/Library"
        try write("store", to: "\(data)/Application Support/default.store")
        try write("journal", to: "\(data)/Application Support/default.store-wal")
        try write("blob", to: "\(data)/Application Support/.default_SUPPORT/_EXTERNAL_DATA/1")
        try write("sync", to: "\(data)/Application Support/Sync/state.json")
        try write("system", to: "\(data)/Application Support/CrashReporter/x.plist")
        try write("cookies", to: "\(data)/WebKit/WebsiteDataStore/\(profile)/Cookies/Cookies.binarycookies")
        try write("default", to: "\(data)/WebKit/WebsiteData/Default/salt")
        let settings = try PropertyListSerialization.data(fromPropertyList: ["homePage": "apple.com"], format: .binary, options: 0)
        try FileManager.default.createDirectory(at: container.appending(path: "Preferences"), withIntermediateDirectories: true)
        try settings.write(to: container.appending(path: "Preferences/\(identifier).plist"))
    }

    @Test func `without a container there is nothing to bring`() {
        #expect(!importer.isNeeded)
    }

    @Test func `everything is copied and the container stays`() throws {
        try fillContainer()
        #expect(importer.isNeeded)

        let settings = try importer.run()

        #expect(settings["homePage"] as? String == "apple.com")
        let own = "Application Support/\(identifier)"
        #expect(read("\(own)/default.store") == "store")
        #expect(read("\(own)/default.store-wal") == "journal")
        #expect(read("\(own)/.default_SUPPORT/_EXTERNAL_DATA/1") == "blob")
        #expect(read("\(own)/Sync/state.json") == "sync")
        #expect(read("\(own)/CrashReporter/x.plist") == nil)
        #expect(read("WebKit/\(identifier)/WebsiteDataStore/\(profile)/Cookies/Cookies.binarycookies") == "cookies")
        #expect(read("Containers/\(identifier)/Data/Library/Application Support/default.store") == "store")
        #expect(!importer.isNeeded)
    }

    /// An import that stopped halfway (no store yet), or what the app's tests left there.
    @Test func `what was already there is replaced, other profiles stay`() throws {
        try fillContainer()
        try write("partial", to: "Application Support/\(identifier)/Sync/state.json")
        try write("other", to: "WebKit/\(identifier)/WebsiteDataStore/other/Cookies")
        try write("old", to: "WebKit/\(identifier)/WebsiteData/Default/salt")
        #expect(importer.isNeeded)

        _ = try importer.run()

        #expect(read("Application Support/\(identifier)/Sync/state.json") == "sync")
        #expect(read("WebKit/\(identifier)/WebsiteDataStore/other/Cookies") == "other")
        #expect(read("WebKit/\(identifier)/WebsiteData/Default/salt") == "default")
    }

    @Test func `an app with its own data keeps them`() throws {
        try fillContainer()
        try write("mine", to: "Application Support/\(identifier)/default.store")
        #expect(!importer.isNeeded)
    }
}
