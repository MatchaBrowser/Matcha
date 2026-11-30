import Foundation
import MatchaCore
import MatchaMac
import WebKit

/// Failure while preparing an extension (task 6.4), shown to the user in their language.
public nonisolated enum ExtensionInstallError: Error, Equatable, LocalizedError {
    /// Neither `.crx`, nor `.xpi`, nor `.zip`, nor a folder.
    case unknownFormat
    /// No `manifest.json` at the root (nor in a single subfolder).
    case noManifest
    /// Damaged or encrypted archive, or in an unsupported format (a too large one is `tooLarge`, review EX22).
    case unreadable
    /// Manifest rejected by WebKit (unsupported manifest version, required field missing…).
    case invalidManifest(String)
    /// Larger than `ExtensionLimits` allow, or too many files.
    case tooLarge
    /// An unpacked folder with a symbolic link or an alias (audit E3).
    case containsLink
    /// The package of an extension from another Mac isn't on the sync server (yet), review SY33.
    case packageNotOnServer

    /// Error reported while reading the package, the archive, or by WebKit.
    public init(_ error: any Error) {
        switch error {
        case let error as ExtensionInstallError:
            self = error
        case ExtensionPackage.Failure.unknownFormat:
            self = .unknownFormat
        case ExtensionUnpacker.Failure.tooLarge, ZipArchive.Failure.tooLarge:
            // Too large, said as such, never “damaged” (review EX22).
            self = .tooLarge
        case ExtensionUnpacker.Failure.link:
            self = .containsLink
        case SyncTransportError.blobNotFound:
            self = .packageNotOnServer
        case is ExtensionPackage.Failure, is ZipArchive.Failure:
            self = .unreadable
        case let error as NSError where error.domain == WKWebExtension.errorDomain:
            self = .invalidManifest(error.localizedDescription)
        default:
            self = .unreadable
        }
    }

    public var errorDescription: String? {
        switch self {
        case .unknownFormat:
            String(localized: "This file is not an extension. Choose a .crx, .xpi or .zip file, or an unpacked folder.", bundle: .module)
        case .noManifest:
            String(localized: "No manifest.json file was found in this extension.", bundle: .module)
        case .unreadable:
            String(localized: "This extension can't be read. The file may be damaged or in an unsupported format.", bundle: .module)
        case let .invalidManifest(message):
            String(localized: "This extension can't be installed: \(message)", bundle: .module)
        case .tooLarge:
            String(localized: "This extension is too large to be installed.", bundle: .module, comment: "Extension install error")
        case .containsLink:
            String(
                localized: "This folder contains links to other files or folders. Matcha only installs a folder without links.",
                bundle: .module, comment: "Extension install error: an unpacked folder with symbolic links or aliases",
            )
        case .packageNotOnServer:
            String(
                localized: "This extension isn't on the sync server yet. Try again in a moment, or install it from its file.",
                bundle: .module, comment: "Extension install error: the package sent by another Mac can't be found on the sync server",
            )
        }
    }
}
