import Foundation
import MatchaCore

/// What the CEF pages of a tab are made from: their profile and the app's scripts.
@MainActor
final class CEFPageConfiguration: BrowserPageConfiguration {
    /// Scripts of the tabs' pages, for a change that reaches those already made (the vault turned on or off).
    private static let tabScripts = NSHashTable<CEFPageScripts>.weakObjects()

    /// What the first address of each page waits for.
    static var beforeFirstLoad: (@MainActor () async -> Void)?

    let profile: any BrowserProfile
    let scripts = CEFPageScripts()
    /// Set while a page asks for a window: the page made then gets the browser CEF makes for it.
    var makesWindow = false
    /// Already a tab's: another one gets its own scripts.
    private var isTaken = false

    init(profile: any BrowserProfile) {
        self.profile = profile
    }

    /// For the pages of a tab, with the app's scripts.
    static func forTab(profile: any BrowserProfile) -> CEFPageConfiguration {
        let configuration = CEFPageConfiguration(profile: profile)
        TabPageScripts.install(in: configuration.scripts, capabilities: CEFEngine.capabilities)
        tabScripts.add(configuration.scripts)
        return configuration
    }

    static func setVaultFill(enabled: Bool) {
        VaultFillScript.setEnabled(enabled, in: tabScripts.allObjects)
    }

    /// Itself for the first tab (a window's page must be made from the configuration given), a new one for the others.
    func forNewTab() -> any BrowserPageConfiguration {
        guard isTaken else {
            isTaken = true
            return self
        }
        let configuration = Self.forTab(profile: profile)
        configuration.isTaken = true
        return configuration
    }

    func makePage() -> any BrowserPage {
        defer { makesWindow = false }
        return CEFPage(configuration: self)
    }

    func servesScheme(_: String) -> Bool {
        false
    }

    func authorizeSourceViewer(_: URL) {}
}
