import Foundation

/// Tabs of a single window, outside any Space (Arc's “This Window”): a tab dragged out of the sidebar opens a window
/// with only itself, and leaves its Space. Same profile, history and settings as the Space it came from. Saved at the
/// top of that Space's today tabs as long as the window is open, so that a crash doesn't lose them (review ON7):
/// “Move to…” puts them into a Space, closing the window closes them (⇧⌘T in their Space brings them back), and
/// quitting the app puts them back into their Space (`BrowserSession.originSpace(of:)`).
@MainActor
public final class WindowTabs: Identifiable {
    public let id = UUID()
    public let tabManager: TabManager
    /// Space the tabs came from, and its profile then: plain values, since that Space can be deleted or reopened in
    /// another profile while the window is open (review ON5).
    public let spaceID: UUID
    public let profileID: UUID?
    /// Brings the window showing these tabs to the front (another window chose one of them); given by the window.
    public var bringWindowToFront: (@MainActor () -> Void)?
    /// Closes the window showing these tabs (their profile was deleted); given by the window.
    public var closeWindow: (@MainActor () -> Void)?

    public init(tabManager: TabManager, space: SpaceSession) {
        self.tabManager = tabManager
        spaceID = space.id
        profileID = space.openedProfileID
    }

    /// Takes in `tab`, a today tab removed from its Space (same profile): same page, same web view.
    public func take(_ tab: BrowserTab) {
        tabManager.attach(tab)
        tabManager.select(tab)
    }

    /// A copy of `tab` (a favorite or pinned tab, which stays in the sidebar), with its back and forward history.
    public func takeCopy(of tab: BrowserTab) {
        tabManager.insertCopy(of: tab, after: nil, select: true)
    }

    /// Gives all the tabs to `target`, in their order, the selected one selected there; nil if there were none.
    /// Same profile: the tabs keep their page and history; otherwise they are recreated from their address, with the
    /// cookies of that profile.
    @discardableResult
    public func move(to target: SpaceSession) -> BrowserTab? {
        let selectedID = tabManager.selectedTabID
        // Same website data, so same profile and same cookies (as `TabTransferPlan`).
        let sameProfile = target.tabManager.profile === tabManager.profile
        var selected: BrowserTab?
        for tab in tabManager.todayTabs.reversed() {
            let moved: BrowserTab?
            if sameProfile {
                moved = tabManager.detach(tab)
                moved.map { target.tabManager.attach($0) }
            } else {
                let url = tab.url
                tabManager.delete(tab)
                moved = target.tabManager.newTab(url: url, select: false)
            }
            if tab.id == selectedID {
                selected = moved
            }
        }
        return selected
    }

    /// The window closes: its tabs close, and ⇧⌘T in `space` (their Space, `BrowserSession.originSpace(of:)`) brings
    /// them back.
    public func close(into space: SpaceSession?) {
        let tabs = tabManager.todayTabs
        tabManager.rememberClosed(tabs)
        if let group = tabManager.closedTabs.popLast() {
            space?.tabManager.closedTabs.append(group)
        }
        tabs.forEach { tabManager.delete($0) }
        tabManager.closePeek()
    }
}
