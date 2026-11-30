import Foundation

nonisolated extension LocalizedStringResource.BundleDescription {
    /// This module's bundle, where its texts are translated (`Resources/Localizable.xcstrings`).
    static var module: Self {
        .atURL(Bundle.module.bundleURL)
    }
}
