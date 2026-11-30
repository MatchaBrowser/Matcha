import Foundation
import Observation
import OSLog
import SwiftData

/// Browser data for the whole app: profiles and Spaces with their tabs, saved in SwiftData.
@MainActor
@Observable
public final class BrowserSession {
    /// Names created at first launch, in the user's language; after that they are the user's data.
    public static var defaultProfileName: String {
        String(localized: "Personal", bundle: .module, comment: "Name of the profile created at first launch")
    }

    /// The key differs from the English text so it is not confused with the “Home” button (home page).
    public static var defaultSpaceName: String {
        String(localized: "Home Space", defaultValue: "Home", bundle: .module, comment: "Name of the Space created at first launch")
    }

    /// Launch argument for an in-memory store (UI tests): nothing is written to disk.
    public nonisolated static let inMemoryStoreKey = "inMemoryStore"
    /// Launch argument for a separately named store (UI tests of saving).
    public nonisolated static let storeNameKey = "storeName"
    /// Launch argument that empties the named store before opening it; never the default store (Debug builds only,
    /// `TestEnvironment`).
    public nonisolated static let resetStoreKey = "resetStore"

    @ObservationIgnored public let container: ModelContainer
    /// What the app gives the session (audit C2): for a private window, its own icons in memory.
    @ObservationIgnored public let services: SessionServices
    /// Session of a private window: nothing is kept (no tabs, cookies, icons or history: `history` is nil).
    @ObservationIgnored public let isPrivate: Bool
    /// Site icons: shared disk cache, or in memory only for a private window.
    @ObservationIgnored public let faviconService: FaviconService
    /// Downloads of this session: those of a private window leave the list when it closes (task 5.1).
    @ObservationIgnored public let downloadScope: DownloadScope
    /// Site permission decisions (task 5.2): saved, or in memory only for a private window.
    @ObservationIgnored public let sitePermissions: SitePermissionStore
    /// Page zoom per site (task 5.4): saved in the settings, or in memory only for a private window or a test
    /// store.
    @ObservationIgnored public let siteZooms: SiteZoomStore
    /// Browsing history (task 5.5); nil for a private window: nothing is remembered.
    @ObservationIgnored public let history: HistoryStore?
    /// Notes (task 12.1); a private window has none, and none can be made there.
    @ObservationIgnored public let notes: NoteStore
    /// Sleeping of hidden tabs (task 5.6), started when the window opens; same rules in a private window.
    @ObservationIgnored public let tabLifecycle = TabLifecycleService()
    /// Sign-in windows opened by the session's pages (task 5.8): private, and closed with it, for a private window; nil
    /// without interface (tests).
    @ObservationIgnored public let popupWindows: (any PopupWindowHosting)?
    /// Blocker (task 6.2): the app's, with the saved exceptions; those changed in a private window or a test store
    /// stay in memory. Nil while the blocker is set aside (`ContentBlockerService.isAvailable`, audit C5): pages don't
    /// go through it.
    @ObservationIgnored public let contentBlocking: ContentBlockerScope?
    public private(set) var spaces: [SpaceSession] = []
    public private(set) var profiles: [ProfileRecord] = []
    /// Website data (cookies, storage) of each profile, by profile identifier, made by the engine.
    @ObservationIgnored private var engineProfiles: [UUID: any BrowserProfile] = [:]
    /// Favorites of each profile, shared by its Spaces (`BrowserSession+Favorites`).
    @ObservationIgnored public var profileFavorites: [UUID?: ProfileFavorites] = [:]
    /// Which window shows each tab, for all the Spaces and windows of the session (review ON2).
    @ObservationIgnored public let displays = TabDisplayRegistry()
    /// Tabs of the windows that show no Space (`BrowserSession+WindowTabs`); observed: tab sleeping follows them.
    public var windowTabs: [WindowTabs] = []
    @ObservationIgnored private var terminationObserver: (any NSObjectProtocol)?

    /// Opens the saved Spaces; at first launch, creates the “Personal” profile and the “Home” Space (“Personnel” and
    /// “Perso” in French). A store that can't be read throws, rather than looking empty (audit R3).
    public init(container: ModelContainer, isPrivate: Bool = false, services appServices: SessionServices) throws {
        self.container = container
        self.isPrivate = isPrivate
        var services = appServices
        if isPrivate {
            services.favicons = FaviconService(directory: nil)
            // A private window shows nothing of the other Macs.
            services.otherMacs = nil
        }
        self.services = services
        faviconService = services.favicons
        downloadScope = isPrivate ? .privateWindow(UUID()) : .regular
        let context = container.mainContext
        let isInMemory = container.configurations.allSatisfy(\.isStoredInMemoryOnly)
        sitePermissions = SitePermissionStore(
            context: isPrivate ? nil : context,
            actions: SiteActionAllowances(defaults: isPrivate || isInMemory ? nil : .standard),
        )
        siteZooms = SiteZoomStore(defaults: isPrivate || isInMemory ? nil : .standard)
        history = isPrivate ? nil : HistoryStore(container: container)
        notes = NoteStore(context: isPrivate ? nil : context)
        popupWindows = services.makePopupWindows(PopupWindowSettings(
            services: services,
            downloadScope: downloadScope,
            siteZooms: siteZooms,
            isPrivate: isPrivate,
        ))
        contentBlocking = services.contentBlocker.map { ContentBlockerScope(service: $0, savesExceptions: !isPrivate && !isInMemory) }
        popupWindows?.contentBlocking = contentBlocking
        let records = try Self.spaceRecords(in: context)
        refreshProfiles()
        spaces = records.map { record in
            SpaceSession(
                record: record,
                context: context,
                profile: engineProfile(for: record.profile),
                services: services,
                downloadScope: downloadScope,
                sitePermissions: sitePermissions,
                siteZooms: siteZooms,
                history: history,
            )
        }
        tabLifecycle.session = self
        spaces.forEach(connect)
        observeNoteTitles()
        terminationObserver = observeTermination()
        history?.onVisitsRemoved = { [weak self] in
            Task { await self?.forgetUnusedIcons() }
        }
    }

    /// App quitting: the tabs of the windows without a Space go back to their Space first, then everything is saved.
    private func observeTermination() -> any NSObjectProtocol {
        NotificationCenter.default
            .addObserver(forName: AppLifecycle.willTerminate, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.returnWindowTabs()
                    self?.saveAll()
                }
            }
    }

    /// A private window's session goes away with it: its observer too (audit R5).
    isolated deinit {
        if let terminationObserver {
            NotificationCenter.default.removeObserver(terminationObserver)
        }
    }

    /// True for an in-memory store (tests): nothing about the user must be remembered.
    public var isInMemory: Bool {
        container.configurations.allSatisfy(\.isStoredInMemoryOnly)
    }

    /// The profile's website data: one per profile, so that cookies and sign-ins do not mix.
    /// With a test store, it writes nothing to disk.
    public func engineProfile(for profile: ProfileRecord?) -> any BrowserProfile {
        let engine = services.engine
        guard let id = profile?.id else {
            return isInMemory ? engine.makeEphemeralProfile() : engine.defaultProfile()
        }
        if let existing = engineProfiles[id] {
            return existing
        }
        let made = isInMemory ? engine.makeEphemeralProfile() : engine.makeProfile(id: id)
        engineProfiles[id] = made
        return made
    }

    /// Forgets the website data of a deleted profile.
    public func forgetEngineProfile(of profileID: UUID) {
        engineProfiles[profileID] = nil
    }

    /// Website data of all profiles (clearing cookies).
    public func allEngineProfiles() -> [any BrowserProfile] {
        profiles.map(engineProfile(for:))
    }

    /// Reloads the list of profiles, in their order.
    /// A failed read keeps the known profiles (audit R3).
    public func refreshProfiles() {
        let descriptor = FetchDescriptor<ProfileRecord>(sortBy: [SortDescriptor(\.order)])
        do {
            profiles = try container.mainContext.fetch(descriptor)
        } catch {
            Logger.app.error("Unreadable profiles: \(error.logSummary, privacy: .public)")
        }
    }

    /// Deletes the website data that no longer belong to any profile (profile deleted while a page was still using
    /// them).
    public func removeOrphanProfileData() async {
        guard !isInMemory else {
            return
        }
        let known = Set(profiles.map(\.id))
        let engine = services.engine
        for identifier in await engine.storedProfileIDs() where !known.contains(identifier) {
            try? await engine.removeStoredProfile(id: identifier)
        }
    }

    /// Session of a private window: in-memory store, non-persistent data stores.
    public static func makePrivate(services: SessionServices) -> BrowserSession {
        // An empty in-memory store: nothing to read that could fail.
        // swiftlint:disable:next force_try
        try! BrowserSession(container: BrowserSchema.makeContainer(inMemory: true), isPrivate: true, services: services)
    }

    /// Saves each Space right away: app quitting, and before sync applies changes (what is less than a second old is not
    /// lost).
    public func saveAll() {
        spaces.forEach { $0.saveNow() }
    }

    public func appendSpace(_ space: SpaceSession) {
        connect(space)
        spaces.append(space)
    }

    /// The Space's tabs follow the session's tab sleeping and blocker, open their sign-in windows in it, are shown by
    /// its windows (`displays`), and share their profile's favorites with its other Spaces.
    private func connect(_ space: SpaceSession) {
        space.tabManager.lifecycle = tabLifecycle
        space.tabManager.popupWindows = popupWindows
        space.tabManager.contentBlocking = contentBlocking
        space.tabManager.displays = displays
        favorites(of: space.openedProfileID).join(space.tabManager)
        // Only one Space of the profile saves its favorites.
        space.store.savesFavorites = { [weak self, weak space] in
            guard let self, let space else {
                return false
            }
            return savesFavorites(space)
        }
        // The windows of their own tabs that came from it are saved with it (review ON7).
        space.store.windowTabs = { [weak self, weak space] in
            guard let self, let space else {
                return []
            }
            return windowTabs.filter { originSpace(of: $0) === space }.flatMap { $0.tabManager.storedTabs() }
        }
    }

    /// The Space leaves the session; the next Space of its profile saves the favorites from now on.
    public func removeSpace(_ space: SpaceSession) {
        spaces.removeAll { $0 === space }
        profileFavorites[space.openedProfileID]?.leave(space.tabManager)
    }

    /// Sorts the Spaces in the order of their records (equal ranks: the identifier breaks the tie).
    public func sortSpaces() {
        spaces.sort { ($0.record.order, $0.id.uuidString) < ($1.record.order, $1.id.uuidString) }
    }
}
