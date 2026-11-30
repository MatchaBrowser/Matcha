import Foundation
import MatchaCore

/// Sentence of each line of what an extension can do: the permissions screen and the alert of a running extension use
/// the same words (review EX27).
public extension ExtensionPermissionSummary.Line {
    var title: String {
        switch self {
        case .allWebsites: String(localized: "Read and change your data on all websites", bundle: .module)
        case .websites: String(localized: "Read and change your data on these websites:", bundle: .module)
        case .browsingHistory: String(localized: "Read your browsing history", bundle: .module)
        case .cookies: String(localized: "Read and change website cookies", bundle: .module)
        case .clipboardRead: String(localized: "Read data you copy and paste", bundle: .module)
        case .clipboardWrite: String(localized: "Change data you copy and paste", bundle: .module)
        case .blockContent: String(localized: "Block content on websites", bundle: .module)
        case .nativeApps: String(localized: "Communicate with apps on your Mac", bundle: .module)
        case .notifications: String(localized: "Show notifications", bundle: .module)
        case .downloads: String(localized: "Manage your downloads", bundle: .module)
        case .bookmarks: String(localized: "Read and change your bookmarks", bundle: .module)
        case .location: String(localized: "Detect your location", bundle: .module)
        case .localFiles: String(localized: "Read your local files", bundle: .module)
        }
    }
}
