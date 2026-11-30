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
    /// False while the blocker is set aside (`FEATURES.md`): it is not started and its settings are hidden
    /// (Privacy, site settings); its code and tests remain. An extension (uBlock Origin Lite) stands in for it in the
    /// meantime.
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
        // Lists from a previous load are removed from the pages before adding the new ones.
        pages.apply(ruleLists) { _ in false }
        ruleLists = loaded.flatMap { $0.ruleLists.map { $0 as any CompiledContentRules } }
        installedLists = loaded.map { InstalledList(entry: $0.entry, record: $0.record) }
        state = .ready
        let compiled = loaded.count { $0.wasCompiled }
        let duration = (clock.now - start).formatted(.units(allowed: [.seconds, .milliseconds]))
        Logger.contentBlocker.info(
            "Lists ready: \(loaded.count, privacy: .public) (\(compiled, privacy: .public) compiled), in \(duration, privacy: .public)",
        )
        applyToPages(reloadingSite: nil)
    }

    /// The main document of `page` is about to be `url` (navigation allowed, or document shown): the lists are added
    /// to it, or removed if its website has an exception for `scope`.
    public func prepare(_ page: any BrowserPage, for url: URL?, scope: ContentBlockerScope?) {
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
