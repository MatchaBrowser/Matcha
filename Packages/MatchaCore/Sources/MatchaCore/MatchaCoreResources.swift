import Foundation

/// The resources of the core, shipped in its own bundle (task 14.10): the notes editor's page, the blocklists, the
/// public suffix list, the passphrases' words and the core's texts.
public nonisolated enum MatchaCoreResources {
    public static var bundle: Bundle {
        .module
    }
}
