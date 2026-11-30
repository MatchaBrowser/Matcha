import Foundation
import MatchaCore
import Observation
import OSLog

/// State of a window's command bar: opening and mode; the text, rows and selection are those of `results`, fed by the
/// open tabs, the tabs of the other Macs, the actions, the history and the suggestions, in that order.
@MainActor
@Observable
public final class CommandBarModel {
    public private(set) var isPresented = false
    public private(set) var mode = CommandBarMode.newTab
    /// Incremented on each open request: the field takes the keyboard back and selects all.
    public private(set) var focusRequest = 0

    @ObservationIgnored public let windowModel: WindowModel
    @ObservationIgnored public let results: CommandBarResults

    /// No side effects: nothing starts before the first opening.
    public init(
        windowModel: WindowModel,
        history: (any HistorySource)? = nil,
        otherMacs: OtherMacsTabs? = nil,
        suggestions: SearchSuggestionsProvider = SearchSuggestionsProvider(),
        ranker: CommandRanker = CommandRanker(),
        now: @escaping () -> Date = { .now },
    ) {
        self.windowModel = windowModel
        let actions = ActionsProvider(windowModel: windowModel)
        results = CommandBarResults(
            providers: [
                OpenTabsProvider(windowModel: windowModel),
                OtherMacsTabsProvider(otherMacs: otherMacs),
                actions,
                NotesProvider(windowModel: windowModel),
                HistoryProvider(source: history),
                suggestions,
            ],
            ranker: ranker,
            now: now,
            pristineActions: actions.available(in:),
        )
    }

    public var text: String {
        results.text
    }

    public var rows: [CommandRow] {
        results.rows
    }

    public var selectedRowID: CommandRow.ID? {
        results.selectedRowID
    }

    public var selectedRow: CommandRow? {
        results.selectedRow
    }

    /// Engine of the current opening (“Search …” subtitles).
    public var searchEngine: SearchEngine {
        results.searchEngine
    }

    // MARK: Opening

    /// ⌘T and “New Tab”: the bar in new tab mode. With a home page for new tabs, the tab is created right away and
    /// the bar opens on its address.
    public func newTab(_ settings: CommandBarSettings) {
        if let home = settings.newTabHomeURL {
            let tab = windowModel.tabManager.newTab(url: home)
            present(.currentTab(tab.id), text: home.absoluteString, pristineURL: home, settings: settings)
        } else {
            present(.newTab, text: "", pristineURL: nil, settings: settings)
        }
    }

    /// ⌘L and the address pill: editing of the displayed tab, or a new tab if there is none.
    public func editCurrentTab(_ settings: CommandBarSettings) {
        if let tab = windowModel.selectedTab {
            // The address shown, never a load the page started (review TR1).
            let url = tab.displayedURL
            present(.currentTab(tab.id), text: url?.absoluteString ?? "", pristineURL: url, settings: settings)
        } else {
            present(.newTab, text: "", pristineURL: nil, settings: settings)
        }
    }

    /// Settings changed while the bar is open (Settings window, bar left open): the engine and suggestions follow
    /// immediately.
    public func apply(_ settings: CommandBarSettings) {
        guard isPresented else {
            return
        }
        results.apply(searchEngine: settings.searchEngine, context: makeContext(settings))
    }

    /// Already open in the same mode: the text stays, the field only takes the keyboard back.
    private func present(_ newMode: CommandBarMode, text: String, pristineURL: URL?, settings: CommandBarSettings) {
        focusRequest += 1
        if isPresented, newMode == mode {
            apply(settings)
            return
        }
        mode = newMode
        results.start(text: text, pristineURL: pristineURL, searchEngine: settings.searchEngine, context: makeContext(settings))
        isPresented = true
        Logger.commandBar.debug("Command bar opened")
    }

    private func makeContext(_ settings: CommandBarSettings) -> CommandContext {
        CommandContext(
            isPrivate: windowModel.session.isPrivate,
            showsSearchSuggestions: settings.showsSearchSuggestions,
            suggestionEngine: settings.suggestionEngine,
        )
    }

    // MARK: Input and selection

    /// New field text: rows rebuilt right away, first row selected, then sources queried in a task.
    public func updateText(_ newText: String) {
        if isPresented {
            results.updateText(newText)
        }
    }

    public func moveSelection(by delta: Int) {
        results.moveSelection(by: delta)
    }

    /// What follows Return (`rowID` nil: the selected row) or a click on a row.
    public func submission(for rowID: CommandRow.ID?) -> CommandBarSubmission {
        guard isPresented else {
            return .ignore
        }
        if results.isBlank {
            return mode == .newTab ? .openEmptyTab : .ignore
        }
        return results.row(for: rowID).map { .run($0.target, mode: mode) } ?? .ignore
    }

    /// Closes the bar and forgets everything except `focusRequest`.
    public func dismiss() {
        guard isPresented else {
            return
        }
        results.reset()
        isPresented = false
        mode = .newTab
        Logger.commandBar.debug("Command bar closed")
    }

    /// Tests: waits for the current search to finish.
    public func waitForPendingResults() async {
        await results.waitForPendingResults()
    }
}
