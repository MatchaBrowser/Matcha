import Foundation

/// Position of the address bar.
public nonisolated enum AddressBarPosition: String, CaseIterable, Identifiable, Sendable {
    /// At the top of the sidebar, as in Arc.
    case sidebar
    /// At the top of the content card, across its full width, with the navigation buttons.
    case top

    public var id: Self {
        self
    }

    public var title: LocalizedStringResource {
        switch self {
        case .sidebar: "In the Sidebar"
        case .top: "Above the Page"
        }
    }
}
