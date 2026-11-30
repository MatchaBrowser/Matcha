import Foundation
import MatchaCore

/// Texts and icons of site permissions (banner, site settings, Settings > Privacy).
public extension SitePermissionKind {
    var title: String {
        switch self {
        case .camera:
            String(localized: "Camera", bundle: .module, comment: "Website permission: the camera")
        case .microphone:
            String(localized: "Microphone", bundle: .module, comment: "Website permission: the microphone")
        case .notifications:
            String(localized: "Notifications", bundle: .module, comment: "Website permission: sending notifications")
        }
    }

    var symbolName: String {
        switch self {
        case .camera:
            "video"
        case .microphone:
            "mic"
        case .notifications:
            "bell"
        }
    }
}

public extension SitePermissionDecision {
    /// State of a remembered decision, in the Settings list.
    var stateTitle: String {
        switch self {
        case .allow:
            String(
                localized: "Allowed",
                bundle: .module, comment: "Settings > Privacy: a website is allowed to use the camera, the microphone or notifications",
            )
        case .deny:
            String(
                localized: "Denied",
                bundle: .module, comment: "Settings > Privacy: a website is not allowed to use the camera, the microphone or notifications",
            )
        }
    }
}
