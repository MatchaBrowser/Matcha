import CryptoKit
import Foundation

/// The account the vault works with, as sync starts it (`VAULT.md` § 5): the client to push with, the keys of the outer
/// layer, this Mac's identity, and where the vault keeps its state.
@MainActor
public struct SyncVaultAccount {
    public let server: SyncServerAddress
    public let accountID: UUID
    /// The client of the account, for the packages of files; nil in tests without a server.
    public let client: SyncAPIClient?
    public let identifiers: SyncIdentifiers
    /// Key of the outer layer of every record (`SYNC.md` § 3.5).
    public let dataKey: SymmetricKey
    public let deviceID: UUID
    public let keychain: SyncKeychain
    /// File of the vault's state, next to the sync state; nil: kept in memory (tests).
    public let stateURL: URL?
    /// The server keeps the vault's envelopes and takes atomic pushes (`SYNC.md` § 4.2).
    public let serverHasVault: Bool
    /// Asks for a sync cycle soon: to read after a conflict, or to send what the vault wrote.
    public let requestCycle: @MainActor () -> Void
    /// Sends a push body under its `Idempotency-Key`: the client's, or a fake server in tests.
    public let push: @MainActor (_ body: Data, _ key: UUID) async throws -> SyncPushResponse
    /// Largest encrypted package the server keeps (`SYNC.md` § 4.2): a chunk of a file of the vault is under it.
    public var maxBlobBytes = SyncServerInfo(api: 1).maximumBlobBytes

    public init(
        server: SyncServerAddress,
        accountID: UUID,
        client: SyncAPIClient? = nil,
        identifiers: SyncIdentifiers,
        dataKey: SymmetricKey,
        deviceID: UUID,
        keychain: SyncKeychain,
        stateURL: URL? = nil,
        serverHasVault: Bool,
        requestCycle: @escaping @MainActor () -> Void,
        push: @escaping @MainActor (_ body: Data, _ key: UUID) async throws -> SyncPushResponse,
        maxBlobBytes: Int = SyncServerInfo(api: 1).maximumBlobBytes,
    ) {
        self.server = server
        self.accountID = accountID
        self.client = client
        self.identifiers = identifiers
        self.dataKey = dataKey
        self.deviceID = deviceID
        self.keychain = keychain
        self.stateURL = stateURL
        self.serverHasVault = serverHasVault
        self.requestCycle = requestCycle
        self.push = push
        self.maxBlobBytes = maxBlobBytes
    }
}

/// The vault, as sync sees it: started and stopped with the account, told after each cycle.
@MainActor
public protocol SyncVaultParticipant: AnyObject {
    func syncDidActivate(_ account: SyncVaultAccount)
    /// Sync stopped: the vault locks. `forgetting`: the user signed out of this Mac or deleted the account from it, the
    /// vault's state is deleted; otherwise (revoked, deleted elsewhere, expired) it stays (`VAULT.md` § 5.5).
    func syncDidDeactivate(forgetting: Bool)
    /// After a cycle that read everything: the vault verifies and writes (`VAULT.md` § 5.2).
    func syncCycleDidFinish(state: SyncState) async
}
