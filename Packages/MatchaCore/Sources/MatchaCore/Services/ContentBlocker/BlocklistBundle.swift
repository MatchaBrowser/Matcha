import Foundation

/// Blocklists shipped in a bundle's resources (task 6.2): the app, or the test bundle for its sample lists. Xcode
/// copies the resources of the synchronized folder flat (`Resources/Blocklists/x.json` ends up in
/// `Contents/Resources/x.json`); a `Blocklists` subfolder is also searched, in case it is kept.
public nonisolated struct BlocklistBundle: Sendable {
    public enum Error: Swift.Error, Equatable {
        /// The file of a list in the manifest is missing from the resources.
        case missingFile(String)
    }

    public static let subdirectory = "Blocklists"
    /// Format of the shipped lists: only a store of this format compiles them.
    public static let format = ContentRuleFormat.webKitJSON

    public let bundle: Bundle
    public var manifestName = BlocklistManifest.resourceName

    public init(
        bundle: Bundle,
        manifestName: String = BlocklistManifest.resourceName,
    ) {
        self.bundle = bundle
        self.manifestName = manifestName
    }

    /// Manifest of the lists; nil if there is none (no list shipped: the blocker stays inactive).
    public func manifest() async throws -> BlocklistManifest? {
        guard let url = url(of: manifestName) else {
            return nil
        }
        return try await BlocklistManifest(data: Self.read(url))
    }

    /// Rules of `entry` (JSON in WebKit's format), read off the main thread.
    public func rules(of entry: BlocklistEntry) async throws -> Data {
        guard let url = url(of: entry.file) else {
            throw Error.missingFile(entry.file)
        }
        return try await Self.read(url)
    }

    private func url(of name: String) -> URL? {
        bundle.url(forResource: name, withExtension: nil, subdirectory: Self.subdirectory)
            ?? bundle.url(forResource: name, withExtension: nil)
    }

    @concurrent
    private static func read(_ url: URL) async throws -> Data {
        try Data(contentsOf: url, options: .mappedIfSafe)
    }
}
