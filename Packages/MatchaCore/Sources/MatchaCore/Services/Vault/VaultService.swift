import CryptoKit
import Foundation
import Observation
import OSLog

/// The vault of the signed-in account (`VAULT.md`): its state on this Mac, locked or open, the list of its items, and
/// their writes through sync. Its keys exist only while it is open (`VaultSession`); on the disk, everything stays as
/// it arrived, encrypted.
@MainActor
@Observable
public final class VaultService {
    public enum Status: Equatable, Sendable {
        case unavailable(Unavailability)
        case locked
        case unlocked
    }

    public enum Unavailability: Equatable, Sendable {
        /// Turned off on this Mac (Settings > Vault).
        case disabled
        /// Sync isn't signed in to an account.
        case signedOut
        /// The account was created before the vault: it has none.
        case noVault
        /// The server doesn't keep vaults (`features` without `vault`).
        case serverWithoutVault
        /// The envelope the server gave doesn't open (`VAULT.md` § 7.1).
        case envelopeUnreadable
    }

    public private(set) var status = Status.unavailable(.signedOut)
    /// The vault is optional: turned off, Matcha doesn't offer it anywhere on this Mac (`setEnabled`).
    public private(set) var isEnabled: Bool
    /// The items, their overviews opened; empty while locked. Set by the service's own extensions only.
    public var items: [VaultListItem] = []
    /// What the last verification found (`VAULT.md` § 5.2, § 5.3).
    public private(set) var notice: VaultNotice?
    /// Last write of the vault, from the root in force (`VAULT.md` § 4.1).
    public private(set) var lastModifiedAt: Date?
    public private(set) var lastModifiedBy: UUID?
    /// The last write failed for a reason the user must know (full account, item too large).
    public private(set) var writeError: (any Error)?

    @ObservationIgnored public let defaults: UserDefaults
    @ObservationIgnored public var account: SyncVaultAccount?
    @ObservationIgnored public var file = VaultStateFile(url: nil)
    @ObservationIgnored public var state = VaultState()
    @ObservationIgnored public var session: VaultSession?
    /// The sync state of the last complete read: what the server shows.
    @ObservationIgnored public var serverState: SyncState?
    @ObservationIgnored public var isWriting = false
    /// The write started by the last edit; tests wait for it.
    @ObservationIgnored public var writeTask: Task<Void, Never>?
    @ObservationIgnored public var lastActivity = Date.now
    @ObservationIgnored public var failedAttempts = 0
    @ObservationIgnored public var attemptsBlockedUntil: Date?
    @ObservationIgnored public var lockTask: Task<Void, Never>?
    /// The public suffix list, read at the first filling (`VAULT.md` § 8.2).
    @ObservationIgnored public var loadedMatcher: VaultURLMatcher?
    @ObservationIgnored public var now: () -> Date = { .now }
    /// Asked before a write is sent while the Mac's clock is far ahead (`VAULT.md` § 5.6).
    @ObservationIgnored public var clockLead: () -> TimeInterval = { 0 }
    /// Tells the interface to forget what it shows (the clipboard, opened files) when the vault locks.
    @ObservationIgnored public var onLock: [@MainActor () -> Void] = []
    /// Tells the pages to stop or start talking to the filling when the vault is turned off or on.
    @ObservationIgnored public var onEnabledChange: [@MainActor (Bool) -> Void] = []

    public static let enabledKey = "vaultEnabled"

    public init(defaults: UserDefaults) {
        self.defaults = defaults
        isEnabled = defaults.object(forKey: Self.enabledKey) as? Bool ?? true
        refreshStatus()
    }

    public var isUnlocked: Bool {
        session != nil
    }

    /// Notes a use of the vault or of the filling: the automatic lock counts from there (`VAULT.md` § 7.3).
    public func noteActivity() {
        lastActivity = now()
    }

    // MARK: Status

    /// Whether Matcha offers the vault in its windows (its button, the filling): turned on, and sync signed in.
    public var isOffered: Bool {
        isEnabled && status != .unavailable(.signedOut)
    }

    /// Turns the vault on or off on this Mac. Off, it's locked, and neither its window nor the filling is offered; its
    /// items stay in the account, and what this Mac verified stays kept for when it's turned on again.
    public func setEnabled(_ enabled: Bool) {
        guard enabled != isEnabled else {
            return
        }
        isEnabled = enabled
        defaults.set(enabled, forKey: Self.enabledKey)
        lock()
        refreshStatus()
        for observe in onEnabledChange {
            observe(enabled)
        }
        Logger.vault.info("Vault turned \(enabled ? "on" : "off", privacy: .public)")
    }

    /// What the vault can be, for the account signed in, while locked.
    public func refreshStatus() {
        guard isEnabled else {
            status = .unavailable(.disabled)
            return
        }
        guard let account else {
            status = .unavailable(.signedOut)
            return
        }
        if session != nil {
            status = .unlocked
        } else if !account.serverHasVault, state.isEmpty {
            status = .unavailable(.serverWithoutVault)
        } else if (try? envelope()) == nil {
            status = .unavailable(.noVault)
        } else {
            status = .locked
        }
    }

    /// The envelope this Mac keeps for the account.
    public func envelope() throws -> SyncVaultEnvelope? {
        guard let account,
              let data = try account.keychain.data(for: .vaultEnvelope, server: account.server, accountID: account.accountID)
        else {
            return nil
        }
        return try JSONDecoder().decode(SyncVaultEnvelope.self, from: data)
    }

    public func saveState() {
        do {
            try file.save(state)
        } catch {
            Logger.vault.error("Vault state not saved: \(error.logSummary, privacy: .public)")
        }
    }

    // MARK: List

    /// The list from the state and the edits of this Mac, overviews opened (from a cache by digest).
    public func rebuildItems() {
        guard let session else {
            items = []
            return
        }
        var list: [VaultListItem] = []
        for id in Set(state.items.keys).union(state.edits.keys) {
            let edit = state.edits[id]
            guard let sealed = edit.map(\.sealed) ?? state.items[id]?.sealed, let overview = session.overview(of: sealed, id: id) else {
                continue
            }
            list.append(VaultListItem(id: id, overview: overview, isWaiting: state.items[id]?.isCited == false, isPending: edit != nil))
        }
        items = list.sorted { $0.overview.title.localizedStandardCompare($1.overview.title) == .orderedAscending }
        notice = state.notice
        let root = state.root.flatMap { try? VaultManifestCrypto.openRoot($0, vaultID: session.keys.vaultID, keys: session.keys) }
        (lastModifiedAt, lastModifiedBy) = (root?.modifiedAt, root?.modifiedBy)
    }

    public func setWriteError(_ error: (any Error)?) {
        writeError = error
    }
}

/// An item of the list: its overview, and how sure its version is.
public nonisolated struct VaultListItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let overview: VaultOverview
    /// The root cites a version this Mac doesn't have yet (`VAULT.md` § 5.2): the one shown is the last verified.
    public let isWaiting: Bool
    /// Changed here, not yet applied by the server.
    public let isPending: Bool

    public init(
        id: UUID,
        overview: VaultOverview,
        isWaiting: Bool,
        isPending: Bool,
    ) {
        self.id = id
        self.overview = overview
        self.isWaiting = isWaiting
        self.isPending = isPending
    }
}

/// The keys of the open vault, and the overviews already opened: forgotten when it locks.
@MainActor
public final class VaultSession {
    /// Kept while open, to wrap it for Touch ID.
    public let rootKey: SymmetricKey
    public let keys: VaultCrypto.Keys
    public let codec: VaultItemCodec
    private var overviews: [String: VaultOverview] = [:]

    public init(vaultRootKey: SymmetricKey) {
        rootKey = vaultRootKey
        keys = VaultCrypto.Keys(vaultRootKey: vaultRootKey)
        codec = VaultItemCodec(keys: keys)
    }

    public func overview(of sealed: VaultSealedItem, id: UUID) -> VaultOverview? {
        let digest = sealed.digest
        if let cached = overviews[digest] {
            return cached
        }
        guard let overview = try? codec.overview(of: sealed, id: id) else {
            return nil
        }
        overviews[digest] = overview
        return overview
    }
}
