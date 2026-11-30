import Foundation

/// What a new tab shows.
public nonisolated enum NewTabPage: String, CaseIterable, Identifiable, Sendable {
    /// Empty tab, cursor in the address bar.
    case blank
    /// Homepage from the settings.
    case homePage

    public var id: Self {
        self
    }

    public var title: LocalizedStringResource {
        switch self {
        case .blank: LocalizedStringResource("Empty Page", bundle: .module, comment: "Option of “New tabs open with”")
        case .homePage: LocalizedStringResource("Your Homepage", bundle: .module, comment: "Option of “New tabs open with”")
        }
    }
}
