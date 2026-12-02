import Foundation
@testable import MatchaCore
import Testing

/// The app's own folders: the container's in the sandbox, a folder named after the app outside it.
struct AppDirectoriesTests {
    private let base = URL(filePath: "/Users/someone/Library/Application Support", directoryHint: .isDirectory)

    @Test func `a sandboxed app keeps its container's folder`() {
        let own = AppDirectories.own(
            in: base,
            bundleIdentifier: "com.matchabrowser.matcha",
            environment: [AppDirectories.containerKey: "com.matchabrowser.matcha"],
        )
        #expect(own == base)
    }

    @Test func `an app outside the sandbox gets a folder of its own`() {
        let own = AppDirectories.own(in: base, bundleIdentifier: "com.matchabrowser.matcha.chromium", environment: [:])
        #expect(own == base.appendingPathComponent("com.matchabrowser.matcha.chromium", isDirectory: true))
    }

    @Test func `without an identifier the folder is the system's`() {
        #expect(AppDirectories.own(in: base, bundleIdentifier: nil, environment: [:]) == base)
        #expect(AppDirectories.own(in: base, bundleIdentifier: "", environment: [:]) == base)
    }
}
