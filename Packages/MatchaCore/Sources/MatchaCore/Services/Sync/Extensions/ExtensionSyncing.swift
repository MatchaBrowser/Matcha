import Foundation

/// The extensions as sync sees them (`SyncService`, `MatchaSyncStore`, `SyncRecordWriter`): their fields, what
/// another Mac sent, their packages. The engine's extensions provide it (WebKit: `ExtensionSyncAdapter`); without
/// extensions, sync has none.
public protocol ExtensionSyncing: AnyObject {
    /// What sync keeps about the extensions (offers, packages, adoptions).
    var synced: SyncedExtensions { get }
    /// Where packages are sent and fetched, during a cycle.
    var transport: (any SyncTransport)? { get set }
    /// Fields of each installed extension, by identifier.
    func fields() -> [String: SyncExtensionFields]
    /// An extension as another Mac sent it.
    func apply(_ fields: SyncExtensionFields)
    /// An extension removed on another Mac.
    func remove(identifier: String)
    /// Extensions adopted since the last cycle (their records are sent again).
    func takeAdopted() -> Set<String>
    func preparePackages(using transport: any SyncTransport, now: Date) async
    func deleteObsoletePackages(using transport: any SyncTransport, recordsSent: Bool) async
}

public extension ExtensionSyncing {
    func preparePackages(using transport: any SyncTransport) async {
        await preparePackages(using: transport, now: .now)
    }

    func deleteObsoletePackages(using transport: any SyncTransport) async {
        await deleteObsoletePackages(using: transport, recordsSent: true)
    }
}
