import CoreServices
import Foundation
import MatchaCore

/// Quarantine attribute (`com.apple.quarantine`) of downloaded files: Gatekeeper asks for confirmation the first
/// time an app, a script or a disk image is opened.
///
/// Matcha checks it at each finished download and sets it if it is missing, or if it doesn't name Matcha: outside the
/// sandbox, WebKit's names no app, or its own network process, depending on the version of macOS, which says which app a
/// file comes from. Through the public API (`URLResourceValues.quarantineProperties`).
/// An attribute that names Matcha stays as it is: in the sandbox of a Mac App Store version, writing it again would only
/// lose its type.
public nonisolated enum DownloadQuarantine {
    /// Outcome of `ensure` (log and tests).
    public enum Outcome: Equatable {
        /// The file already carried the attribute, with the name of Matcha.
        case alreadyQuarantined
        /// The attribute was missing or didn't name Matcha, which set it.
        case added
        /// The attribute is missing and could not be set.
        case failed
    }

    /// Name of the app, as macOS records it in the attribute.
    public static var agentName: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Matcha"
    }

    /// Properties of a downloaded file: the app, the “web download” type, the address of the file and that of the
    /// page it comes from (http and https only: a `data:` address contains the file itself).
    public static func properties(sourceURL: URL?, pageURL: URL?, agentName: String, bundleIdentifier: String?) -> [String: Any] {
        var properties: [String: Any] = [
            kLSQuarantineAgentNameKey as String: agentName,
            kLSQuarantineTypeKey as String: kLSQuarantineTypeWebDownload as String,
        ]
        properties[kLSQuarantineAgentBundleIdentifierKey as String] = bundleIdentifier
        properties[kLSQuarantineDataURLKey as String] = recordedURL(sourceURL)
        properties[kLSQuarantineOriginURLKey as String] = recordedURL(pageURL)
        return properties
    }

    /// Address recorded in the properties: http and https only, without user name or password.
    public static func recordedURL(_ url: URL?) -> URL? {
        guard let url, ["http", "https"].contains(url.scheme?.lowercased()),
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else {
            return nil
        }
        components.user = nil
        components.password = nil
        return components.url
    }

    /// Quarantine properties of the file, nil if it has none (or if it is unreadable).
    public static func currentProperties(of fileURL: URL) -> [String: Any]? {
        // Fresh URL: resource values are cached per object.
        try? URL(fileURLWithPath: fileURL.path).resourceValues(forKeys: [.quarantinePropertiesKey]).quarantineProperties
    }

    /// Checks that the file carries the attribute with the name of Matcha, and sets it with `properties` otherwise.
    public static func ensure(on fileURL: URL, properties: @autoclosure () -> [String: Any]) -> Outcome {
        guard currentProperties(of: fileURL)?[kLSQuarantineAgentNameKey as String] as? String != agentName else {
            return .alreadyQuarantined
        }
        var target = URL(fileURLWithPath: fileURL.path)
        var values = URLResourceValues()
        values.quarantineProperties = properties()
        guard (try? target.setResourceValues(values)) != nil, currentProperties(of: fileURL) != nil else {
            return .failed
        }
        return .added
    }
}
