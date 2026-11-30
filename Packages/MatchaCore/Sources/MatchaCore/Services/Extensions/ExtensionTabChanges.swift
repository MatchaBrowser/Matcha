import Foundation

/// Properties of a tab that changed (pure equivalent of `WKWebExtension.TabChangedProperties`).
public nonisolated struct ExtensionTabChanges: OptionSet, Hashable, Sendable {
    public let rawValue: Int

    public static let loading = ExtensionTabChanges(rawValue: 1 << 0)
    public static let pinned = ExtensionTabChanges(rawValue: 1 << 1)
    public static let playingAudio = ExtensionTabChanges(rawValue: 1 << 2)
    public static let title = ExtensionTabChanges(rawValue: 1 << 3)
    public static let url = ExtensionTabChanges(rawValue: 1 << 4)
    public static let zoomFactor = ExtensionTabChanges(rawValue: 1 << 5)

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// What differs from `old` to `new`.
    public init(from old: ExtensionBrowserState.Tab, to new: ExtensionBrowserState.Tab) {
        var changes: ExtensionTabChanges = []
        if old.isLoading != new.isLoading {
            changes.insert(.loading)
        }
        if old.isPinned != new.isPinned {
            changes.insert(.pinned)
        }
        if old.isPlayingAudio != new.isPlayingAudio {
            changes.insert(.playingAudio)
        }
        if old.title != new.title {
            changes.insert(.title)
        }
        if old.url != new.url {
            changes.insert(.url)
        }
        if old.zoomFactor != new.zoomFactor {
            changes.insert(.zoomFactor)
        }
        self = changes
    }
}
