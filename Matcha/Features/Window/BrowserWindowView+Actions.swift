import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import SwiftUI

/// What the browser window does for its menus, its command bar and its buttons (audit C3: the view keeps its layout,
/// the actions are here).
extension BrowserWindowView {
    /// Settings read each time the command bar opens, and followed while it is open.
    var commandBarSettings: CommandBarSettings {
        CommandBarSettings(
            searchEngine: searchEngine,
            newTabPage: newTabPage,
            homePage: homePage,
            showsSearchSuggestions: showsSearchSuggestions,
            suggestionSource: suggestionSource,
        )
    }

    var commandBarExecutor: CommandBarExecutor {
        CommandBarExecutor(
            model: commandBar,
            window: window,
            openSettings: { openSettings() },
            openNotesLibrary: { openWindow(id: MatchaApp.notesWindowID) },
            revealInSpace: miniWindows.map { manager in
                { tab, space in
                    manager.actInMainWindow(on: space)
                    space.tabManager.select(tab)
                    manager.reveal(tab, in: space) { openWindow(id: MatchaApp.browserWindowID) }
                }
            },
        )
    }

    var windowActions: WindowActions {
        let homeURL = homeURL
        return WindowActions(
            target: WindowActions.Target(model: ObjectIdentifier(model), window: window.map(ObjectIdentifier.init), homeURL: homeURL),
            newTab: openCommandBarForNewTab,
            editAddress: editAddress,
            isCommandBarPresented: commandBar.isPresented,
            closeCommandBar: commandBarExecutor.cancel,
            toggleSidebar: toggleSidebar,
            isSidebarVisible: isSidebarVisible,
            toggleDownloads: toggleDownloads,
            isDownloadsPanelShown: isDownloadsPanelShown,
            toggleNotesPanel: model.notesPanel.isAvailable ? { withMotion(.easeInOut(duration: 0.2)) { model.notesPanel.toggle() } } : nil,
            isNotesPanelShown: model.notesPanel.isOpen,
            // `hasURL` and not `url`: the window is not recomputed on each address change.
            copyURL: model.frontTab?.hasURL == true ? { model.copySelectedTabURL(to: .system) } : nil,
            goHome: homeURL.map { url in { goHome(to: url) } },
            spaceID: session.isPrivate ? nil : model.space.id,
            spaceNames: session.spaces.map(\.record.name),
            currentSpaceIndex: model.spaceIndex,
            selectSpace: { index in withMotion(.easeInOut(duration: 0.3)) { model.selectSpace(at: index) } },
            newSpace: { withMotion(.easeInOut(duration: 0.3)) { model.newSpace() } },
            showTab: showTab,
            isPrivate: session.isPrivate,
            importFromArc: session.isPrivate ? nil : { models.arcImport.chooseFile(in: window) },
        )
    }

    /// ⌘1 to ⌘9, ⌃⇥ and ⌃⇧⇥: like a click in the sidebar, which closes the command bar and the peek (even on the
    /// tab already displayed).
    func showTab(_ tab: BrowserTab) {
        commandBar.dismiss()
        model.closePeek()
        model.activate()
        TabActivation.activate(tab, in: tabManager)
    }

    /// ⌘T and “New Tab”: the command bar, or a tab on the home page.
    func openCommandBarForNewTab() {
        // A single floating layer: the command bar closes the peek.
        model.closePeek()
        commandBar.newTab(commandBarSettings)
    }

    /// ⌘L and the address pill: the command bar on the address of the displayed tab.
    func editAddress() {
        // A single floating layer: the command bar closes the peek.
        model.closePeek()
        commandBar.editCurrentTab(commandBarSettings)
    }

    func toggleSidebar() {
        withMotion(.easeInOut(duration: 0.2)) {
            isSidebarVisible.toggle()
            isFloatingSidebarHovered = false
        }
    }

    /// ⌥⌘L: hides the downloads panel if it is visible; otherwise shows the hidden sidebar, then opens it.
    func toggleDownloads() {
        let show = !isDownloadsPanelShown
        withMotion(.easeInOut(duration: 0.2)) {
            if show, !isSidebarVisible {
                isSidebarVisible = true
                isFloatingSidebarHovered = false
            }
            model.isDownloadsPresented = show
        }
    }

    /// Action of the Home button, if it is displayed and a home page is set; made from the homepage alone, without
    /// making all the window's actions again (review IU1).
    var homeButtonAction: (() -> Void)? {
        guard showsHomeButton, let url = homeURL else {
            return nil
        }
        return { goHome(to: url) }
    }

    var homeURL: URL? {
        BrowserSettings.homeURL(from: homePage, searchEngine: searchEngine)
    }

    /// Loads the home page in the selected tab, or in a new tab if there is none.
    func goHome(to url: URL) {
        model.closePeek()
        model.activate()
        if let tab = model.selectedTab {
            tab.load(url)
        } else {
            tabManager.newTab(url: url)
        }
    }

    // MARK: Opening

    /// Window opened during use: where a dragged tab was dropped, or just below and to the right of the front window
    /// (⌘N, “Open in New Window”). Once only: a window restored at launch keeps its place.
    func placeAtRequestedOrigin() {
        guard let window else {
            return
        }
        if let origin = state.origin {
            BrowserWindowFrame.place(window, topLeft: origin)
        } else if state.cascades {
            BrowserWindowFrame.cascade(window)
        }
        state.origin = nil
        state.cascades = false
    }
}
