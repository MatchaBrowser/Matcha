import Foundation
import Observation

/// A browser window's view of a Space: the tab it selected there. Each window has one per Space it has shown, so two
/// windows can show the same Space on different tabs; the Space's `TabManager` acts for the active one, the viewer of
/// the window in front (`TabManager.activeViewer`). Made and released by the `TabManager` only.
@MainActor
@Observable
public final class TabViewer: Identifiable {
    public let id = UUID()
    /// Selected tab: shown in the window, or shown by another window (`TabDisplayRegistry`).
    public var selectedTabID: BrowserTab.ID?
    /// Its window is open and shows this Space.
    public var isOnScreen = false
    /// Held by an open window; a viewer left by a closed window keeps its selection for the next one.
    @ObservationIgnored public var isInUse = false
    /// Space whose tabs it shows (`TabManager.adopt`).
    @ObservationIgnored public weak var tabManager: TabManager?

    public init(selectedTabID: BrowserTab.ID? = nil) {
        self.selectedTabID = selectedTabID
    }

    /// Tabs this viewer displays: its selected tab's split, otherwise the tab alone.
    public var displayedTabIDs: [BrowserTab.ID] {
        tabManager?.layout.displayedTabIDs(selected: selectedTabID) ?? []
    }
}
