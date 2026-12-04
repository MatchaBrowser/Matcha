import Foundation
import Observation
import OSLog

/// Ad and tracker blocker (task 6.2), one for the whole app: all profiles, mini windows and private windows. At
/// launch, the shipped lists (`BlocklistBundle`, in WebKit's format) are looked up or compiled in the engine's store
/// (`BlocklistLoader`, `ContentBlockerService+WebKit`)
/// without blocking the interface: pages load without the blocker until then, then the lists are added to each
/// tracked page and to the following ones. Each page has its own scripts; before each navigation of its
/// main document, its lists are added to it, or removed if its website has an exception (`ContentBlockerScope`). An
/// `ignore-previous-rules` rule does not carry over from one list to another in WebKit: a separate exception list
/// would have no effect (`DECISIONS.md`). Global setting “Block ads and trackers” (on by default); changing it
/// applies to the next loads, without reloading the pages.
@MainActor
@Observable
public final class ContentBlockerService {
    /// False while the blocker is set aside with WebKit (`FEATURES.md`): it is not started and its settings are hidden
    /// (Privacy, site settings); its code and tests remain. An extension (uBlock Origin Lite) stands in for it in the
    /// meantime. An engine that filters requests (Chromium, without extensions) has it (`start(filterLists:)`).
    public static let isAvailable = false

    public enum State: Equatable {
        /// Not started (host app of the unit tests, tests).
        case idle
        case loading
        case ready
    }

    /// A ready list, for the settings.
    public struct InstalledList: Identifiable, Equatable {
        public let entry: BlocklistEntry
        public let record: CompiledBlocklist

        public init(
            entry: BlocklistEntry,
            record: CompiledBlocklist,
        ) {
            self.entry = entry
            self.record = record
        }

        public var id: String {
            entry.identifier
        }
    }

    public private(set) var state = State.idle
    /// Ready lists, in manifest order.
    public private(set) var installedLists: [InstalledList] = []
    /// “Block ads and trackers” setting.
    public var isEnabled: Bool {
        didSet {
            guard isEnabled != oldValue else {
                return
            }
            defaults?.set(isEnabled, forKey: BrowserSettings.Key.blocksAdsAndTrackers)
            let state = isEnabled ? "on" : "off"
            Logger.contentBlocker.info("Blocker \(state, privacy: .public)")
            applyToPages(reloadingSite: nil)
        }
    }

    /// Websites where the blocker is turned off, saved.
    @ObservationIgnored public let exceptions: ContentBlockerExceptions
    @ObservationIgnored private let defaults: UserDefaults?
    @ObservationIgnored private var ruleLists: [any CompiledContentRules] = []
    @ObservationIgnored private var pages = ContentBlockerPages()
    /// Set by `start(filterLists:)`: the pages also hide elements.
    @ObservationIgnored private var hidesElements = false
    @ObservationIgnored private var filter: ContentFilter?
    /// Reading of the lists on the Mac, at launch.
    @ObservationIgnored private var reading: Task<Void, Never>?
    /// Website of an address for exceptions (replaced in tests: their `obtest:` pages have no website).
    @ObservationIgnored public var siteOfURL: (URL?) -> String? = ContentBlockerExceptions.site(for:)

    /// `defaults`: settings and remembered compiled lists; nil (tests): nothing is read or written.
    public init(defaults: UserDefaults?) {
        self.defaults = defaults
        exceptions = ContentBlockerExceptions(defaults: defaults)
        isEnabled = BrowserSettings.blocksAdsAndTrackers(in: defaults)
    }

    /// True when at least one list is ready.
    public var hasLists: Bool {
        !installedLists.isEmpty
    }

    /// Tracked pages that are still open (tests).
    public var trackedPageCount: Int {
        pages.count
    }

    /// At app launch: prepares the shipped lists in the engine's `store`, in the background. No effect if it is already
    /// started, nor with a store of another format than the shipped lists'.
    public func start<Store: ContentRuleListStoring>(store: Store) where Store.RuleList: CompiledContentRules {
        guard state == .idle else {
            return
        }
        guard store.format == BlocklistBundle.format else {
            Logger.contentBlocker.notice("The engine compiles another rule format: blocker inactive")
            return
        }
        state = .loading
        Task {
            await load(from: BlocklistBundle(bundle: MatchaCoreResources.bundle), store: store)
        }
    }

    /// Prepares the lists of `source` in `store`, then adds them to the tracked pages. Tests pass their own lists and a
    /// temporary store, never the app's.
    public func load<Store: ContentRuleListStoring>(
        from source: BlocklistBundle,
        store: Store,
    ) async where Store.RuleList: CompiledContentRules {
        state = .loading
        let clock = ContinuousClock()
        let start = clock.now
        let entries = await manifestEntries(from: source)
        let loader = BlocklistLoader(store: store, readRules: { try await source.rules(of: $0) })
        let loaded = await loader.load(entries, previous: CompiledBlocklist.load(from: defaults))
        CompiledBlocklist.save(loaded.map(\.record), to: defaults)
        install(
            loaded.flatMap { $0.ruleLists.map { $0 as any CompiledContentRules } },
            of: loaded.map { InstalledList(entry: $0.entry, record: $0.record) },
        )
        let compiled = loaded.count { $0.wasCompiled }
        let duration = (clock.now - start).formatted(.units(allowed: [.seconds, .milliseconds]))
        Logger.contentBlocker.info(
            "Lists ready: \(loaded.count, privacy: .public) (\(compiled, privacy: .public) compiled), in \(duration, privacy: .public)",
        )
    }

    /// `rules` replace those of a previous load, on the pages too.
    private func install(_ rules: [any CompiledContentRules], of lists: [InstalledList]) {
        pages.apply(ruleLists) { _ in false }
        ruleLists = rules
        installedLists = lists
        state = .ready
        applyToPages(reloadingSite: nil)
    }

    /// At app launch, for an engine that filters requests: the lists of `store`, then their updates as long as the app runs.
    public func start(filterLists store: FilterListStore) {
        guard state == .idle else {
            return
        }
        state = .loading
        hidesElements = true
        let reading = Task { [weak self] in
            if let self {
                await load(store)
            }
        }
        self.reading = reading
        Task { [weak self] in
            await reading.value
            while !Task.isCancelled {
                await self?.refresh(store)
                // Sooner without any list (no network at the first launch).
                try? await Task.sleep(for: self?.hasLists == true ? .seconds(3600) : .seconds(60))
                guard self != nil else {
                    return
                }
            }
        }
    }

    /// Until the lists on the Mac are read, at launch: a page that loads before keeps its ads, even from one video to the
    /// next on YouTube, which never loads another document.
    public func waitForLists() async {
        if isEnabled {
            await reading?.value
        }
    }

    private func refresh(_ store: FilterListStore) async {
        if isEnabled || !hasLists, await store.refresh() {
            await load(store)
        } else if state == .loading {
            state = .ready
        }
    }

    /// Reads the lists of `store`, if there are any.
    func load(_ store: FilterListStore) async {
        let saved = await store.saved()
        guard !saved.isEmpty else {
            return
        }
        let filter = await Self.read(saved)
        self.filter = filter
        install([filter], of: zip(saved, filter.ruleCounts).map { saved, count in
            let version = saved.date.formatted(.iso8601.year().month().day())
            let entry = BlocklistEntry(
                identifier: saved.list.identifier,
                name: saved.list.name,
                version: version,
                file: "",
                license: saved.list.license,
                homepage: saved.list.homepage,
            )
            return InstalledList(entry: entry, record: CompiledBlocklist(
                identifier: entry.identifier,
                version: version,
                storeIdentifiers: [],
                ruleCount: count,
                compiledAt: saved.date,
            ))
        })
        Logger.contentBlocker.info("Filters ready: \(filter.ruleCounts.reduce(0, +), privacy: .public)")
    }

    @concurrent
    private static func read(_ saved: [FilterListStore.Saved]) async -> ContentFilter {
        ContentFilter(lists: saved.map(\.text), trusted: Set(saved.indices.filter { saved[$0].list.isTrusted }))
    }

    @concurrent
    private static func styleSheet(_ filter: ContentFilter, url: String, found: [String]?) async -> String {
        filter.styleSheet(for: url, found: found)
    }

    /// The elements of `page` are hidden while its lists are on it.
    private func hideElements(of page: any BrowserPage) {
        guard hidesElements, !pages.isTracked(page) else {
            return
        }
        let scripts = page.pageScripts
        ElementHidingScript.install(in: scripts, handler: ElementHidingMessageHandler { [weak self, weak scripts] url, found in
            guard let self, let scripts, let filter, pages.hasLists(scripts) else {
                return ""
            }
            return await Self.styleSheet(filter, url: url, found: found)
        })
    }

    /// The main document of `page` is about to be `url` (navigation allowed, or document shown): the lists are added
    /// to it, or removed if its website has an exception for `scope`.
    public func prepare(_ page: any BrowserPage, for url: URL?, scope: ContentBlockerScope?) {
        hideElements(of: page)
        let key = pages.track(page, site: siteOfURL(url), scope: scope)
        pages.apply(ruleLists, only: key, blocks: blocks)
    }

    /// Turns the blocker off (`isExcepted`) or back on for `site`, saved; its open pages reload.
    public func setException(_ isExcepted: Bool, forSite site: String) {
        guard let site = ContentBlockerExceptions.normalized(site), exceptions.set(isExcepted, forSite: site) else {
            return
        }
        Logger.contentBlocker.info("Blocker \(isExcepted ? "turned off" : "turned on again", privacy: .public) on a site")
        exceptionsDidChange(forSite: site)
    }

    /// The exception for `site` changed (saved, or in a private window): the pages of that website whose state
    /// changes reload.
    public func exceptionsDidChange(forSite site: String) {
        applyToPages(reloadingSite: site)
    }

    /// Adds or removes the lists on all pages; reloads those of `site` that changed.
    private func applyToPages(reloadingSite site: String?) {
        let changed = pages.apply(ruleLists, blocks: blocks)
        guard let site else {
            return
        }
        for page in changed where page.site == site {
            page.page?.reloadPage()
        }
    }

    /// True if the lists must be on `page`: blocker on, lists ready, website without an exception.
    private func blocks(_ page: ContentBlockerPages.Page) -> Bool {
        guard isEnabled, !ruleLists.isEmpty else {
            return false
        }
        guard let site = page.site, let scope = page.scope else {
            return true
        }
        return !scope.isExcepted(site: site)
    }

    private func manifestEntries(from source: BlocklistBundle) async -> [BlocklistEntry] {
        do {
            let lists = try await source.manifest()?.lists ?? []
            if lists.isEmpty {
                Logger.contentBlocker.info("No blocklist shipped: blocker inactive")
            }
            return lists
        } catch {
            Logger.contentBlocker.error("Unreadable blocklist manifest, blocker inactive: \(error.logSummary, privacy: .public)")
            return []
        }
    }
}
