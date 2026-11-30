import Foundation
import OSLog
import SwiftData

/// Options chosen in the preview of the Arc import (task 7.1).
public struct ArcImportOptions: Equatable {
    /// Matcha profile that receives Arc's default profile; nil: the first profile.
    public var profileID: UUID?
    /// Arc's open tabs added to the Today tabs of their Space.
    public var includesOpenTabs = false

    public init(
        profileID: UUID? = nil,
        includesOpenTabs: Bool = false,
    ) {
        self.profileID = profileID
        self.includesOpenTabs = includesOpenTabs
    }
}

/// What an import added.
public struct ImportSummary: Equatable {
    public var profiles = 0
    public var spaces = 0
    public var folders = 0
    public var tabs = 0
    public var favorites = 0

    public init(
        profiles: Int = 0,
        spaces: Int = 0,
        folders: Int = 0,
        tabs: Int = 0,
        favorites: Int = 0,
    ) {
        self.profiles = profiles
        self.spaces = spaces
        self.folders = folders
        self.tabs = tabs
        self.favorites = favorites
    }
}

/// Imports an Arc sidebar (task 7.1): each Arc Space becomes a new Space (name, icon, colors, pinned tabs and folders,
/// and its open tabs if requested), the profiles added in Arc become profiles, the favorites join those of their
/// profile (without duplicate addresses). The new Spaces are saved with their content, then opened; the favorites of an
/// already open profile join those of its Spaces (`favoritesManager`), which share them; those of a profile without an
/// open Space are saved directly, like those of a created profile (review SV8).
@MainActor
public struct ArcImporter {
    public let session: BrowserSession
    /// True if the SF symbol exists on this Mac (replaced in the tests).
    /// Whether the platform has this symbol (`SystemSymbol.exists` on the Mac, given by the interface).
    public var symbolExists: (String) -> Bool = { _ in true }

    public init(
        session: BrowserSession,
        symbolExists: @escaping (String) -> Bool = { _ in true },
    ) {
        self.session = session
        self.symbolExists = symbolExists
    }

    /// Imports `sidebar`; returns the summary and the created Spaces, in order.
    public func importSidebar(_ sidebar: ArcSidebar, options: ArcImportOptions) -> (summary: ImportSummary, spaces: [SpaceSession]) {
        let context = session.container.mainContext
        var summary = ImportSummary()
        let target = session.profiles.first { $0.id == options.profileID } ?? session.profiles.first
        let (profiles, created) = resolveProfiles(of: sidebar, defaultProfile: target, context: context)
        summary.profiles = created.count
        // Favorites of the profiles without an open Space (created ones included): saved before their Spaces open,
        // which will read them.
        let closed = profiles.values.filter { session.favoritesManager(of: $0.id) == nil }
        summary.favorites = insertFavorites(sidebar.favorites, profiles: profiles, only: closed, context: context)
        // Spaces: one per Arc Space, and an empty Space for a created profile that has none.
        var records: [SpaceRecord] = []
        for arcSpace in sidebar.spaces {
            let record = insertSpace(named: arcSpace.name, in: profiles[arcSpace.profile] ?? target, at: records.count, context: context)
            if let symbol = ArcAppearance.spaceSymbol(for: arcSpace.icon, symbolExists: symbolExists) {
                record.symbol = symbol
            }
            if let theme = ArcAppearance.theme(for: arcSpace.colors) {
                record.themeData = theme.encoded()
            }
            var content = SpaceContent()
            insert(arcSpace.pinned, folder: nil, context: context, into: &content, summary: &summary)
            if options.includesOpenTabs {
                content.tabs += openTabs(ImportNode.flattenedTabs(of: arcSpace.openTabs), context: context)
                summary.tabs += ImportNode.tabCount(of: arcSpace.openTabs)
            }
            // Attached from the Space, all at once: tab by tab, each one updated the whole list (review SV9).
            record.tabs = content.tabs
            record.folders = content.folders
            records.append(record)
        }
        for profile in created where !records.contains(where: { $0.profile === profile }) {
            records.append(insertSpace(named: "", in: profile, at: records.count, context: context))
        }
        session.save(context)
        if !created.isEmpty {
            session.refreshProfiles()
        }
        let opened = records.map(session.openSpace)
        summary.spaces = opened.count
        summary.favorites += importFavorites(sidebar.favorites, profiles: profiles, skipping: closed)
        Logger.imports.info(
            "Arc import: \(summary.spaces, privacy: .public) Spaces, \(summary.tabs, privacy: .public) tabs",
        )
        return (summary, opened)
    }

    // MARK: Profiles

    /// Matcha profile for each Arc profile: `defaultProfile` for the default one, the profile with the same name if it
    /// exists (a new import does not duplicate it), otherwise a created profile. Also returns the created profiles.
    private func resolveProfiles(
        of sidebar: ArcSidebar,
        defaultProfile: ProfileRecord?,
        context: ModelContext,
    ) -> (profiles: [ArcSidebar.Profile: ProfileRecord], created: [ProfileRecord]) {
        var profiles: [ArcSidebar.Profile: ProfileRecord] = [:]
        profiles[.default] = defaultProfile
        var created: [ProfileRecord] = []
        let firstOrder = (session.profiles.map(\.order).max() ?? -1) + 1
        for name in sidebar.customProfiles {
            if let existing = session.profiles.first(where: { $0.name == name }) {
                profiles[.custom(name)] = existing
                continue
            }
            let profile = ProfileRecord(name: name, order: firstOrder + created.count)
            context.insert(profile)
            created.append(profile)
            profiles[.custom(name)] = profile
        }
        return (profiles, created)
    }

    // MARK: Records

    /// Favorites of the `only` profiles, saved directly (their Spaces are not open yet): at the end of their favorites,
    /// without the addresses already there. Returns their number.
    private func insertFavorites(
        _ favorites: [ArcSidebar.Profile: [ImportedTab]],
        profiles: [ArcSidebar.Profile: ProfileRecord],
        only closed: [ProfileRecord],
        context: ModelContext,
    ) -> Int {
        var count = 0
        for (key, tabs) in favorites {
            guard let profile = profiles[key], closed.contains(where: { $0 === profile }) else {
                continue
            }
            let existing = profile.favorites ?? []
            let present = Set(existing.compactMap { $0.pinnedURL ?? $0.url })
            let first = (existing.map(\.order).max() ?? -1) + 1
            for (offset, tab) in Self.withoutDuplicates(tabs).filter({ !present.contains($0.url) }).enumerated() {
                let record = TabRecord(url: tab.url, title: tab.title, place: .favorite, order: first + offset)
                context.insert(record)
                record.pinnedURL = tab.url
                record.pinnedTitle = tab.title
                record.customTitle = tab.customTitle
                record.profile = profile
                record.lastActivity = .distantPast
                count += 1
            }
        }
        return count
    }

    /// Arc's open tabs, for the Today tabs of the Space.
    private func openTabs(_ tabs: [ImportedTab], context: ModelContext) -> [TabRecord] {
        tabs.enumerated().map { order, tab in
            // A today tab has no name of its own: Arc's shows until the page loads.
            let record = TabRecord(url: tab.url, title: tab.customTitle ?? tab.title, place: .today, order: order)
            context.insert(record)
            record.lastActivity = .distantPast
            return record
        }
    }

    /// Tabs and folders made for a Space, attached to it at the end.
    private struct SpaceContent {
        var tabs: [TabRecord] = []
        var folders: [FolderRecord] = []
    }

    /// New Space at the end, with the icon and theme a Space added by hand would have (then replaced by Arc's if it has
    /// them); without a name, “Space N”.
    private func insertSpace(named name: String, in profile: ProfileRecord?, at offset: Int, context: ModelContext) -> SpaceRecord {
        let index = session.spaces.count + offset
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let record = SpaceRecord(
            name: trimmed
                .isEmpty ? String(localized: "Space \(index + 1)", bundle: .module, comment: "Default name of a new Space") : trimmed,
            symbol: BrowserSession.spaceSymbols[index % BrowserSession.spaceSymbols.count],
            order: (session.spaces.map(\.record.order).max() ?? -1) + 1 + offset,
        )
        context.insert(record)
        record.profile = profile
        record.themeData = SpaceTheme.presets[index % SpaceTheme.presets.count].encoded()
        return record
    }

    /// Pinned tabs and folders, in order (tabs and folders of the same container share their index); the tabs of a
    /// folder are attached to it at once.
    private func insert(
        _ nodes: [ImportNode],
        folder: FolderRecord?,
        context: ModelContext,
        into content: inout SpaceContent,
        summary: inout ImportSummary,
    ) {
        var folderTabs: [TabRecord] = []
        for (order, node) in nodes.enumerated() {
            switch node {
            case let .tab(tab):
                let record = TabRecord(url: tab.url, title: tab.title, place: .pinned, order: order)
                context.insert(record)
                record.pinnedURL = tab.url
                record.pinnedTitle = tab.title
                record.customTitle = tab.customTitle
                record.lastActivity = .distantPast
                content.tabs.append(record)
                folderTabs.append(record)
                summary.tabs += 1
            case let .folder(name, children):
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                let record = FolderRecord(name: trimmed.isEmpty ? String(localized: "New Folder", bundle: .module) : trimmed, order: order)
                context.insert(record)
                record.parent = folder
                content.folders.append(record)
                summary.folders += 1
                insert(children, folder: record, context: context, into: &content, summary: &summary)
            }
        }
        folder?.tabs = folderTabs
    }

    /// Favorites of the profiles already there: at the end of their favorites, without the addresses already in
    /// favorites. Returns the number of favorites added.
    private func importFavorites(
        _ favorites: [ArcSidebar.Profile: [ImportedTab]],
        profiles: [ArcSidebar.Profile: ProfileRecord],
        skipping created: [ProfileRecord],
    ) -> Int {
        var added = 0
        for (key, tabs) in favorites {
            guard let profile = profiles[key], !created.contains(where: { $0 === profile }),
                  let manager = session.favoritesManager(of: profile.id)
            else {
                continue
            }
            let present = Set(manager.favoriteTabs.compactMap { $0.pinnedURL ?? $0.url })
            let new = Self.withoutDuplicates(tabs).filter { !present.contains($0.url) }
            manager.appendFavorites(new.map { tab in
                StoredTab(
                    id: UUID(),
                    url: tab.url,
                    title: tab.title,
                    pinnedURL: tab.url,
                    pinnedTitle: tab.title,
                    customTitle: tab.customTitle,
                    lastActivity: .distantPast,
                    interactionState: nil,
                )
            })
            added += new.count
        }
        return added
    }

    /// Each address only once, in order.
    public static func withoutDuplicates(_ tabs: [ImportedTab]) -> [ImportedTab] {
        var seen: Set<URL> = []
        return tabs.filter { seen.insert($0.url).inserted }
    }
}
