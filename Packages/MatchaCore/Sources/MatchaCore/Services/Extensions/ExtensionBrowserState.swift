import Foundation

/// What extensions see of the windows and tabs at a given moment (task 6.3). Pure type: two successive states are
/// compared by `ExtensionEventPlanner`, which derives from them the events to give to the extension controller. Windows
/// and tabs are designated by their identifier.
public nonisolated struct ExtensionBrowserState: Equatable, Sendable {
    /// A window: its tabs in order, the active tab (the one in front) and the selected tabs (the panes of the displayed
    /// split, the active tab included).
    public struct Window: Equatable, Sendable {
        public var id: UUID
        public var tabIDs: [UUID]
        public var activeTabID: UUID?
        public var selectedTabIDs: Set<UUID> = []

        public init(
            id: UUID,
            tabIDs: [UUID],
            activeTabID: UUID? = nil,
            selectedTabIDs: Set<UUID> = [],
        ) {
            self.id = id
            self.tabIDs = tabIDs
            self.activeTabID = activeTabID
            self.selectedTabIDs = selectedTabIDs
        }
    }

    /// Properties of a tab tracked by extensions (`tabs.onUpdated`).
    public struct Tab: Equatable, Sendable {
        public var title: String?
        public var url: URL?
        public var isLoading = false
        public var isPlayingAudio = false
        public var isPinned = false
        public var zoomFactor = 1.0

        public init(
            title: String? = nil,
            url: URL? = nil,
            isLoading: Bool = false,
            isPlayingAudio: Bool = false,
            isPinned: Bool = false,
            zoomFactor: Double = 1.0,
        ) {
            self.title = title
            self.url = url
            self.isLoading = isLoading
            self.isPlayingAudio = isPlayingAudio
            self.isPinned = isPinned
            self.zoomFactor = zoomFactor
        }
    }

    /// Location of a tab: its window and its index in it.
    public struct Location: Equatable, Sendable {
        public var windowID: UUID
        public var index: Int

        public init(
            windowID: UUID,
            index: Int,
        ) {
            self.windowID = windowID
            self.index = index
        }
    }

    /// Windows, in the order in which they were seen.
    public var windows: [Window] = []
    public var tabs: [UUID: Tab] = [:]
    /// Active window (the app's key window); nil if no window seen by extensions is.
    public var focusedWindowID: UUID?

    public init(
        windows: [Window] = [],
        tabs: [UUID: Tab] = [:],
        focusedWindowID: UUID? = nil,
    ) {
        self.windows = windows
        self.tabs = tabs
        self.focusedWindowID = focusedWindowID
    }

    public func window(withID id: UUID) -> Window? {
        windows.first { $0.id == id }
    }

    /// Location of each tab; a tab present twice keeps the first one.
    public func locations() -> [UUID: Location] {
        var result: [UUID: Location] = [:]
        for window in windows {
            for (index, id) in window.tabIDs.enumerated() where result[id] == nil {
                result[id] = Location(windowID: window.id, index: index)
            }
        }
        return result
    }
}

/// An event to give to the extension controller (`WKWebExtensionController.didOpenTab…`).
public nonisolated enum ExtensionEvent: Equatable, Sendable {
    /// Window opened; WebKit opens its tabs itself (`didOpenWindow`).
    case openWindow(UUID)
    case openTab(UUID)
    /// Tab moved: from index `fromIndex` of window `oldWindowID` (the same one or another).
    case moveTab(UUID, fromIndex: Int, oldWindowID: UUID)
    case changeTab(UUID, ExtensionTabChanges)
    /// New active tab of its window; WebKit then reads the window's selected tabs again.
    case activateTab(UUID, previousTabID: UUID?)
    case selectTabs([UUID])
    case deselectTabs([UUID])
    case closeTab(UUID, windowIsClosing: Bool)
    case closeWindow(UUID)
    case focusWindow(UUID?)
}
