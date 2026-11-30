import Foundation

/// App appearance: the system's, or always light, or always dark.
public nonisolated enum AppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: Self {
        self
    }

    public var title: LocalizedStringResource {
        switch self {
        case .system: LocalizedStringResource("System", bundle: .module, comment: "Appearance option that follows the macOS setting")
        case .light: LocalizedStringResource("Light", bundle: .module, comment: "Appearance option")
        case .dark: LocalizedStringResource("Dark", bundle: .module, comment: "Appearance option")
        }
    }
}
