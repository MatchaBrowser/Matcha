import AppKit
import MatchaCore
import MatchaEngineWebKit
import MatchaMac
import MatchaShared
import SwiftUI

/// General settings: default browser and links from other apps, homepage, new tabs, search and suggestions, link
/// peek, renaming tabs with a double click, the notes panel, memory of inactive tabs, quitting the app, its updates, language.
struct GeneralSettingsView: View {
    /// Nil in the builds that don't update themselves: no setting then.
    let updater: (any AppUpdater)?
    @AppStorage(BrowserSettings.Key.homePage) private var homePage = BrowserSettings.homePage
    @AppStorage(BrowserSettings.Key.newTabPage) private var newTabPage = BrowserSettings.newTabPage
    @AppStorage(BrowserSettings.Key.searchEngine) private var searchEngine = BrowserSettings.searchEngine
    @AppStorage(BrowserSettings.Key.showsSearchSuggestions) private var showsSearchSuggestions = BrowserSettings.showsSearchSuggestions
    @AppStorage(BrowserSettings.Key.searchSuggestionSource) private var suggestionSource = BrowserSettings.searchSuggestionSource
    @AppStorage(BrowserSettings.Key.confirmBeforeQuitting) private var confirmBeforeQuitting = BrowserSettings.confirmBeforeQuitting
    @AppStorage(BrowserSettings.Key.opensPinnedLinksInPeek) private var opensPinnedLinksInPeek = BrowserSettings.opensPinnedLinksInPeek
    @AppStorage(BrowserSettings.Key.renamesTabsOnDoubleClick) private var renamesOnDoubleClick = BrowserSettings.renamesTabsOnDoubleClick
    @AppStorage(BrowserSettings.Key.keepsNotesPanelOpen) private var keepsNotesPanelOpen = BrowserSettings.keepsNotesPanelOpen
    @AppStorage(BrowserSettings.Key.tabSuspensionDelay) private var tabSuspensionDelay = BrowserSettings.tabSuspensionDelay
    /// Homepage being typed: saved on Return, when the field loses focus or when Settings close, not at each keystroke,
    /// which recomputed every browser window (review IU1).
    @State private var homePageDraft: String?
    @FocusState private var isHomePageFocused: Bool

    var body: some View {
        Form {
            DefaultBrowserSection()
            Section {
                TextField("Homepage", text: homePageField, prompt: Text("e.g. apple.com"))
                    .focused($isHomePageFocused)
                    .onSubmit(saveHomePage)
                    .onChange(of: isHomePageFocused) { _, isFocused in
                        if !isFocused {
                            saveHomePage()
                        }
                    }
                    .onDisappear(perform: saveHomePage)
                    .accessibilityIdentifier("homePageField")
                Picker("New tabs open with", selection: $newTabPage) {
                    ForEach(NewTabPage.allCases) { page in
                        Text(page.title).tag(page)
                    }
                }
                .disabled((homePageDraft ?? homePage).trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Section {
                Picker("Search engine", selection: $searchEngine) {
                    ForEach(SearchEngine.allCases, id: \.self) { engine in
                        Text(verbatim: engine.name).tag(engine)
                    }
                }
                .accessibilityIdentifier("searchEnginePicker")
                Toggle("Show search engine suggestions", isOn: $showsSearchSuggestions)
                    .accessibilityIdentifier("searchSuggestionsToggle")
                // Review A7: another engine may suggest, the search stays with the search engine.
                Picker(selection: $suggestionSource) {
                    ForEach(SuggestionSource.allCases, id: \.self) { source in
                        suggestionSourceTitle(source).tag(source)
                    }
                } label: {
                    Text("Suggestions from", comment: "Settings > General: which search engine suggests searches in the command bar")
                }
                .disabled(!showsSearchSuggestions)
                .accessibilityIdentifier("suggestionSourcePicker")
            } footer: {
                let suggestionEngine = suggestionSource.engine(for: searchEngine)
                Text("What you type in the command bar is sent to \(suggestionEngine.name) to suggest searches. Never in private windows.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle("Open links to other websites from Favorites and pinned tabs in Peek", isOn: $opensPinnedLinksInPeek)
                    .accessibilityIdentifier("pinnedLinksInPeekToggle")
            } footer: {
                Text("""
                Shift-click a link to open it in Peek without leaving the page. \
                With this option, Favorites and pinned tabs stay on their website.
                """, comment: "Settings > General: note under the Peek toggle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle("Double-click a pinned tab or a favorite to rename it", isOn: $renamesOnDoubleClick)
                    .accessibilityIdentifier("doubleClickRenameToggle")
            }
            Section {
                Toggle("Keep the notes panel open when switching tabs", isOn: $keepsNotesPanelOpen)
                    .accessibilityIdentifier("keepsNotesPanelOpenToggle")
            } footer: {
                Text(
                    "Otherwise, the panel closes when you switch tabs. Following a link in the same tab keeps it open.",
                    comment: "Settings > General: note under the notes panel toggle",
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Section {
                Picker("Free memory of inactive tabs after", selection: $tabSuspensionDelay) {
                    ForEach(TabSuspensionDelay.allCases) { delay in
                        Text(delay.title).tag(delay)
                    }
                }
                .accessibilityIdentifier("tabSuspensionDelayPicker")
            } footer: {
                Text("""
                Tabs you haven't looked at for this long free their memory, and sooner when your Mac runs low on memory. \
                They stay in the sidebar and reload when you show them; text typed in a page may be lost. \
                Tabs playing sound, using the camera or microphone, or allowed to send notifications are never affected.
                """, comment: "Settings > General: note under “Free memory of inactive tabs after”")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Section {
                Toggle("Ask before quitting", isOn: $confirmBeforeQuitting)
                if let updater {
                    Toggle(
                        "Check for updates automatically",
                        isOn: Binding { updater.checksAutomatically } set: { updater.checksAutomatically = $0 },
                    )
                    .accessibilityIdentifier("automaticUpdateChecksToggle")
                }
            }
            Section {
                LabeledContent("Language") {
                    Button("Change Language…", action: openLanguageSettings)
                        .accessibilityIdentifier("changeLanguageButton")
                }
            } footer: {
                Text("Matcha follows the language of macOS. To use another language in Matcha only, choose it in System Settings.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        // The window takes the height of its content: no scroll bar.
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
    }

    /// System Settings > General > Language & Region, where you choose the language of each app.
    private func openLanguageSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Localization-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    /// The draft while typing, otherwise the saved homepage.
    private var homePageField: Binding<String> {
        Binding { homePageDraft ?? homePage } set: { homePageDraft = $0 }
    }

    /// “Search engine (Google)”, or the name of another engine.
    private func suggestionSourceTitle(_ source: SuggestionSource) -> Text {
        source == .searchEngine
            ? Text(
                "Search engine (\(searchEngine.name))",
                comment: "Settings > General, Suggestions from: the chosen search engine; %@ is its name",
            )
            : Text(verbatim: source.engine(for: searchEngine).name)
    }

    private func saveHomePage() {
        if let homePageDraft, homePageDraft != homePage {
            homePage = homePageDraft
        }
        homePageDraft = nil
    }
}
