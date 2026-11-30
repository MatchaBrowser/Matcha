import Foundation

/// What this Mac keeps of the vault of an account (`VAULT.md` § 5.2, § 7.4): its verified state, the changes made here
/// that haven't been applied by the server yet, and the batch in flight. Everything that matters is encrypted as it
/// arrived: the identifiers of the items, dates and the clock are the only things in clear text. Kept apart from
/// `SyncState`: the server can't erase it (`VAULT.md` § 5.5).
public nonisolated struct VaultState: Codable, Equatable, Sendable {
    /// The vault it belongs to (`VaultCrypto.Keys.vaultID`); nil until the vault was opened once here.
    public var vaultID: UUID?
    /// The sealed `manifest` of the root in force, and its version vector (in clear, to compare while locked).
    public var root: Data?
    public var clock: [String: Int] = [:]
    /// The sealed `manifest` of each bucket the root in force cites.
    public var buckets: [String: Data] = [:]
    /// For each item the root in force cites, the version this Mac holds of it.
    public var items: [UUID: VaultHeldItem] = [:]
    /// Changes made here, not yet applied by the server (`VAULT.md` § 5.1): sealed, they survive a lock or a restart.
    public var edits: [UUID: VaultEdit] = [:]
    /// The batch sent and not yet answered: sent again as it is, with its key (`SYNC.md` § 4.6).
    public var inFlight: VaultBatch?
    /// The server versions of the records of the vault this Mac knows: the `baseVersion` of its next write.
    public var versions: [UUID: Int] = [:]
    /// Last repair of each record (`VAULT.md` § 5.3): at most one a day.
    public var repairs: [UUID: Date] = [:]
    /// Packages of files no longer cited, and since when (`VAULT.md` § 6): deleted after 30 days.
    public var obsoleteBlobs: [UUID: Date] = [:]
    /// Packages sent whose item may not be applied yet.
    public var pendingBlobs: Set<UUID> = []
    /// What the last verification found, for the interface.
    public var notice: VaultNotice?

    public init(
        vaultID: UUID? = nil,
        root: Data? = nil,
        clock: [String: Int] = [:],
        buckets: [String: Data] = [:],
        items: [UUID: VaultHeldItem] = [:],
        edits: [UUID: VaultEdit] = [:],
        inFlight: VaultBatch? = nil,
        versions: [UUID: Int] = [:],
        repairs: [UUID: Date] = [:],
        obsoleteBlobs: [UUID: Date] = [:],
        pendingBlobs: Set<UUID> = [],
        notice: VaultNotice? = nil,
    ) {
        self.vaultID = vaultID
        self.root = root
        self.clock = clock
        self.buckets = buckets
        self.items = items
        self.edits = edits
        self.inFlight = inFlight
        self.versions = versions
        self.repairs = repairs
        self.obsoleteBlobs = obsoleteBlobs
        self.pendingBlobs = pendingBlobs
        self.notice = notice
    }

    public var isEmpty: Bool {
        root == nil && items.isEmpty && edits.isEmpty
    }

    /// The version to build on for `id`: the larger of the one kept here and the one the sync engine read.
    public func baseVersion(of id: UUID, engine: Int?) -> Int? {
        switch (versions[id], engine) {
        case let (mine?, theirs?): max(mine, theirs)
        case let (mine, theirs): mine ?? theirs
        }
    }
}

/// The version of an item this Mac holds (`VAULT.md` § 5.2).
public nonisolated struct VaultHeldItem: Codable, Equatable, Sendable {
    public var sealed: VaultSealedItem
    /// Date and Mac of its overview, to tell a newer version from a rollback while comparing.
    public var modifiedAt: Date?
    public var modifiedBy: UUID?
    /// The root in force cites this version; false: the last verified version, shown while the cited one waits.
    public var isCited = true
    /// In the trash: its overview's `trashedAt`.
    public var trashedAt: Date?

    public init(
        sealed: VaultSealedItem,
        modifiedAt: Date? = nil,
        modifiedBy: UUID? = nil,
        isCited: Bool = true,
        trashedAt: Date? = nil,
    ) {
        self.sealed = sealed
        self.modifiedAt = modifiedAt
        self.modifiedBy = modifiedBy
        self.isCited = isCited
        self.trashedAt = trashedAt
    }

    public var digest: String {
        sealed.digest
    }
}

/// A change made on this Mac, not yet applied (`VAULT.md` § 5.1, § 5.4).
public nonisolated struct VaultEdit: Codable, Equatable, Sendable {
    /// The new version; nil for a deletion for good (the item was in the trash).
    public var sealed: VaultSealedItem?
    /// The verified version it started from, for a merge if another Mac changed it meanwhile; nil for a new item.
    public var base: VaultSealedItem?
    public var modifiedAt: Date?
    public var modifiedBy: UUID?
    public var trashedAt: Date?
    /// Packages of the files this version adds, already sent.
    public var blobs: [UUID] = []

    public init(
        sealed: VaultSealedItem? = nil,
        base: VaultSealedItem? = nil,
        modifiedAt: Date? = nil,
        modifiedBy: UUID? = nil,
        trashedAt: Date? = nil,
        blobs: [UUID] = [],
    ) {
        self.sealed = sealed
        self.base = base
        self.modifiedAt = modifiedAt
        self.modifiedBy = modifiedBy
        self.trashedAt = trashedAt
        self.blobs = blobs
    }
}

/// A batch of the vault, encrypted, with its key (`SYNC.md` § 4.6).
public nonisolated struct VaultBatch: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        /// Items, buckets and root, all or nothing.
        case atomic
        /// Items of a large write, before the atomic batch that cites them (`VAULT.md` § 5.1).
        case staging
        /// Records sent back as they are (`VAULT.md` § 5.3).
        case repair
    }

    public var kind: Kind
    public var key: UUID
    public var changes: [SyncServerChange]
    /// The new root and buckets this batch writes, sealed, and the clock of the root: they become the state in force
    /// once applied.
    public var root: Data?
    public var clock: [String: Int] = [:]
    public var buckets: [String: Data] = [:]
    /// The items it writes, as they become in the state.
    public var items: [UUID: VaultHeldItem] = [:]
    /// The items it deletes for good.
    public var deletions: Set<UUID> = []

    public init(
        kind: Kind,
        key: UUID,
        changes: [SyncServerChange],
        root: Data? = nil,
        clock: [String: Int] = [:],
        buckets: [String: Data] = [:],
        items: [UUID: VaultHeldItem] = [:],
        deletions: Set<UUID> = [],
    ) {
        self.kind = kind
        self.key = key
        self.changes = changes
        self.root = root
        self.clock = clock
        self.buckets = buckets
        self.items = items
        self.deletions = deletions
    }
}

/// What the vault tells the user after a verification (`VAULT.md` § 5.2, § 5.3).
public nonisolated enum VaultNotice: String, Codable, Equatable, Sendable {
    /// A reconciliation or a repair: the server's vault was incomplete or older than this Mac's.
    case completedFromThisMac
    /// Items cited by the root that couldn't be verified yet.
    case itemsWaiting
    /// Records of the vault, but no readable root, and no state here: waiting for another Mac.
    case waitingForAnotherMac
}
