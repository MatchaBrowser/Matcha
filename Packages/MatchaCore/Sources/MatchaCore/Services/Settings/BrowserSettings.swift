import Foundation

/// Browser settings: keys in `UserDefaults` and default values.
/// Views read them with `@AppStorage(BrowserSettings.Key…)`.
public nonisolated enum BrowserSettings {
    public enum Key {
        public static let searchEngine = "searchEngine"
        public static let appearance = "appearance"
        public static let confirmBeforeQuitting = "confirmBeforeQuitting"
        public static let homePage = "homePage"
        public static let newTabPage = "newTabPage"
        public static let showsHomeButton = "showsHomeButton"
        public static let addressBarPosition = "addressBarPosition"
        public static let hiddenSidebarStyle = "hiddenSidebarStyle"
        public static let showsNavigationButtons = "showsNavigationButtons"
        public static let showsSearchSuggestions = "showsSearchSuggestions"
        public static let searchSuggestionSource = "searchSuggestionSource"
        public static let opensPinnedLinksInPeek = "opensPinnedLinksInPeek"
        public static let renamesTabsOnDoubleClick = "renamesTabsOnDoubleClick"
        public static let keepsNotesPanelOpen = "keepsNotesPanelOpen"
        public static let tabSuspensionDelay = "tabSuspensionDelay"
        public static let blocksAdsAndTrackers = "blocksAdsAndTrackers"
        public static let externalLinkDestination = "externalLinkDestination"
        public static let showsDeveloperTools = "showsDeveloperTools"
        public static let filesFromOtherAppsReadFolder = "filesFromOtherAppsReadFolder"
    }

    public static let searchEngine = SearchEngine.defaultEngine
    public static let appearance = AppearanceMode.system
    /// Off: tabs come back at the next launch (audit R7); some want it against a stray ⌘Q.
    public static let confirmBeforeQuitting = false
    /// Homepage as typed; empty until one is chosen.
    public static let homePage = ""
    public static let newTabPage = NewTabPage.blank
    public static let showsHomeButton = false
    public static let addressBarPosition = AddressBarPosition.sidebar
    /// Hidden sidebar: gone, as in Arc; the column of icons is a choice.
    public static let hiddenSidebarStyle = HiddenSidebarStyle.hidden
    public static let showsNavigationButtons = true
    /// Search engine suggestions in the command bar (never in a private window).
    public static let showsSearchSuggestions = true
    /// Who suggests them: the search engine, until the user chooses another one (review A7).
    public static let searchSuggestionSource = SuggestionSource.defaultSource
    /// Links from a favorite or a pinned tab to another site open in the peek (task 4.4), as in Arc; off by
    /// default: a plain click keeps its behavior until you choose otherwise.
    public static let opensPinnedLinksInPeek = false
    /// A double click on a pinned tab or a favorite renames it, as in Arc; off by default: the context menu renames
    /// (`TabDoubleClickRename`).
    public static let renamesTabsOnDoubleClick = false
    /// The notes panel stays open from one tab to the next (task 12.3); off, it closes when another tab is selected.
    public static let keepsNotesPanelOpen = true
    /// Memory freed after 30 minutes without being displayed (task 5.6).
    public static let tabSuspensionDelay = TabSuspensionDelay.thirtyMinutes
    /// Ad and tracker blocker (task 6.2), on as soon as lists are bundled.
    public static let blocksAdsAndTrackers = true
    // Web developer tools (`WebInspection`): as in Safari, off by default; on in Debug.
    #if DEBUG
        public static let showsDeveloperTools = true
    #else
        public static let showsDeveloperTools = false
    #endif
    /// Links from other apps (task 8.2): in a mini window, like Little Arc.
    public static let externalLinkDestination = ExternalLinkDestination.miniWindow
    /// A local page received from another app reads only itself (review WB11): any process can send one. On, it reads
    /// its folder, as a page opened with ⌘O.
    public static let filesFromOtherAppsReadFolder = false

    /// Address of the homepage typed in the settings, interpreted as in the address bar;
    /// nil if it is empty.
    public static func homeURL(from text: String, searchEngine: SearchEngine) -> URL? {
        AddressResolver(searchEngine: searchEngine).resolve(text)
    }

    /// Value of the alert before quitting in `defaults`, or its default value. `bool(forKey:)` also reads the “YES” and
    /// “NO” of launch arguments (`as? Bool` ignores them).
    public static func confirmsBeforeQuitting(in defaults: UserDefaults = .standard) -> Bool {
        guard defaults.object(forKey: Key.confirmBeforeQuitting) != nil else {
            return confirmBeforeQuitting
        }
        return defaults.bool(forKey: Key.confirmBeforeQuitting)
    }

    /// Value of the setting of the files received from other apps in `defaults`, or its default value.
    public static func readsFolderOfFilesFromOtherApps(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: Key.filesFromOtherAppsReadFolder) == nil
            ? filesFromOtherAppsReadFolder
            : defaults.bool(forKey: Key.filesFromOtherAppsReadFolder)
    }

    /// Value of the notes panel setting in `defaults`, or its default value.
    public static func notesPanelStaysOpen(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: Key.keepsNotesPanelOpen) == nil ? keepsNotesPanelOpen : defaults.bool(forKey: Key.keepsNotesPanelOpen)
    }

    /// Value of the peek setting in `defaults`, or its default value. `bool(forKey:)` also reads the
    /// “YES” and “NO” of launch arguments (`as? Bool` ignores them).
    public static func pinnedLinksOpenInPeek(in defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: Key.opensPinnedLinksInPeek) == nil
            ? opensPinnedLinksInPeek
            : defaults.bool(forKey: Key.opensPinnedLinksInPeek)
    }

    /// Suspension delay of hidden tabs in `defaults` (minutes, a number or the text of a launch argument
    /// such as “-tabSuspensionDelay 0”), or its default value if the value is missing or is not an option.
    public static func tabSuspensionDelay(in defaults: UserDefaults = .standard) -> TabSuspensionDelay {
        let stored = defaults.object(forKey: Key.tabSuspensionDelay)
        let minutes = (stored as? NSNumber)?.intValue ?? (stored as? String).flatMap { Int($0) }
        return minutes.flatMap(TabSuspensionDelay.init(rawValue:)) ?? tabSuspensionDelay
    }

    /// Value of the blocker setting in `defaults` (“YES” and “NO” of launch arguments included), or its
    /// default value; without settings (tests), the default value.
    public static func blocksAdsAndTrackers(in defaults: UserDefaults?) -> Bool {
        guard let defaults, defaults.object(forKey: Key.blocksAdsAndTrackers) != nil else {
            return blocksAdsAndTrackers
        }
        return defaults.bool(forKey: Key.blocksAdsAndTrackers)
    }
}
