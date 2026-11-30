import CryptoKit
import Foundation

/// Derivation parameters of the master password (`kdf`, `SYNC.md` § 3.1): PBKDF2-SHA256, 16-byte salt.
public nonisolated struct SyncKDF: Codable, Equatable, Sendable {
    public static let algorithmName = "pbkdf2-sha256"
    /// This Matcha's bounds: a server can neither lower the work to guess the password faster, nor raise it to freeze
    /// this Mac in an endless computation.
    public static let minimumIterations = 600_000
    public static let maximumIterations = 10_000_000
    public static let saltLength = 16

    public var algorithm: String
    public var iterations: Int
    public var salt: Data

    public init(
        algorithm: String,
        iterations: Int,
        salt: Data,
    ) {
        self.algorithm = algorithm
        self.iterations = iterations
        self.salt = salt
    }

    /// New random salt.
    public static func random(iterations: Int = minimumIterations) -> SyncKDF {
        SyncKDF(algorithm: algorithmName, iterations: iterations, salt: SyncCrypto.randomBytes(saltLength))
    }

    public var isAcceptable: Bool {
        algorithm == Self.algorithmName && (Self.minimumIterations ... Self.maximumIterations).contains(iterations)
            && salt.count == Self.saltLength
    }
}

/// Master password (`SYNC.md` § 3.1): normalized to Unicode NFKD, then encoded as UTF-8; at least 12 characters.
public nonisolated enum SyncPassword {
    public static let minimumLength = 12

    public static func normalized(_ password: String) -> Data {
        Data(password.decomposedStringWithCompatibilityMapping.utf8)
    }

    public static func isLongEnough(_ password: String) -> Bool {
        password.count >= minimumLength
    }
}

/// Keys of a sync account (`SYNC.md` § 3.2). Neither the password, nor the master key, nor the recovery key is ever
/// saved; only the account key and the Secret Key stay in this Mac's keychain.
public nonisolated enum SyncAccountKeys {
    public static let accountKeyAAD = Data("matcha.account-key.v1".utf8)

    /// Keys derived from the password and the Secret Key: `authKey` proves knowledge of both, `wrapKey` wraps the
    /// account key.
    public struct PasswordKeys: Sendable {
        public let authKey: SymmetricKey
        public let wrapKey: SymmetricKey

        public init(
            authKey: SymmetricKey,
            wrapKey: SymmetricKey,
        ) {
            self.authKey = authKey
            self.wrapKey = wrapKey
        }
    }

    /// Computes the master key (slow: PBKDF2), then the subkeys of master key ‖ Secret Key; rejects a password that is
    /// too short or parameters that are too weak.
    public static func passwordKeys(password: String, secretKey: SyncSecretKey, kdf: SyncKDF) throws -> PasswordKeys {
        guard SyncPassword.isLongEnough(password) else {
            throw SyncCryptoError.passwordTooShort
        }
        guard kdf.isAcceptable else {
            throw SyncCryptoError.weakKDF
        }
        // The `masterKey` of SYNC.md.
        let passwordKey = try SyncCrypto.pbkdf2(
            password: SyncPassword.normalized(password),
            salt: kdf.salt,
            iterations: kdf.iterations,
        )
        let keyMaterial = SymmetricKey(data: passwordKey + secretKey.bytes)
        return PasswordKeys(
            authKey: SyncCrypto.subkey(of: keyMaterial, info: "matcha.auth.v1"),
            wrapKey: SyncCrypto.subkey(of: keyMaterial, info: "matcha.wrap.v1"),
        )
    }

    /// Keys derived from the recovery key.
    public static func recoveryKeys(_ recoveryKey: SyncRecoveryKey) -> PasswordKeys {
        let key = SymmetricKey(data: recoveryKey.bytes)
        return PasswordKeys(
            authKey: SyncCrypto.subkey(of: key, info: "matcha.recovery-auth.v1"),
            wrapKey: SyncCrypto.subkey(of: key, info: "matcha.recovery-wrap.v1"),
        )
    }

    /// Key for the records.
    public static func dataKey(accountKey: SymmetricKey) -> SymmetricKey {
        SyncCrypto.subkey(of: accountKey, info: "matcha.data.v1")
    }

    /// Key of the identifiers derived from a name (`SyncIdentifiers`).
    public static func idKey(accountKey: SymmetricKey) -> SymmetricKey {
        SyncCrypto.subkey(of: accountKey, info: "matcha.id.v1")
    }

    public static func wrap(_ accountKey: SymmetricKey, with wrapKey: SymmetricKey) throws -> Data {
        try SyncCrypto.seal(accountKey.withUnsafeBytes { Data($0) }, key: wrapKey, aad: accountKeyAAD)
    }

    /// Unwrapped account key; a failure means a tampered envelope or a wrong key.
    public static func unwrap(_ wrapped: Data, with wrapKey: SymmetricKey) throws -> SymmetricKey {
        let bytes = try SyncCrypto.open(wrapped, key: wrapKey, aad: accountKeyAAD)
        guard bytes.count == 32 else {
            throw SyncCryptoError.unreadable
        }
        return SymmetricKey(data: bytes)
    }

    /// Data for creating an account (`SYNC.md` § 3.3): salt, Secret Key, account key, vault root key and recovery key
    /// drawn at random.
    public struct Creation: Sendable {
        public let kdf: SyncKDF
        public let authKey: Data
        public let wrappedAccountKey: Data
        public let wrappedVaultRootKey: Data
        public let recoveryAuthKey: Data
        public let recoveryWrappedAccountKey: Data
        public let recoveryWrappedVaultRootKey: Data
        public let secretKey: SyncSecretKey
        public let accountKey: SymmetricKey
        public let vaultRootKey: SymmetricKey
        public let recoveryKey: SyncRecoveryKey

        public init(
            kdf: SyncKDF,
            authKey: Data,
            wrappedAccountKey: Data,
            wrappedVaultRootKey: Data,
            recoveryAuthKey: Data,
            recoveryWrappedAccountKey: Data,
            recoveryWrappedVaultRootKey: Data,
            secretKey: SyncSecretKey,
            accountKey: SymmetricKey,
            vaultRootKey: SymmetricKey,
            recoveryKey: SyncRecoveryKey,
        ) {
            self.kdf = kdf
            self.authKey = authKey
            self.wrappedAccountKey = wrappedAccountKey
            self.wrappedVaultRootKey = wrappedVaultRootKey
            self.recoveryAuthKey = recoveryAuthKey
            self.recoveryWrappedAccountKey = recoveryWrappedAccountKey
            self.recoveryWrappedVaultRootKey = recoveryWrappedVaultRootKey
            self.secretKey = secretKey
            self.accountKey = accountKey
            self.vaultRootKey = vaultRootKey
            self.recoveryKey = recoveryKey
        }
    }

    public static func creation(password: String, iterations: Int = SyncKDF.minimumIterations) throws -> Creation {
        let kdf = SyncKDF.random(iterations: iterations)
        let secretKey = SyncSecretKey.random()
        let keys = try passwordKeys(password: password, secretKey: secretKey, kdf: kdf)
        let accountKey = SymmetricKey(size: .bits256)
        // The only moment the client has both `wrapKey` and the recovery key (`VAULT.md` § 2.2).
        let vaultRootKey = SymmetricKey(size: .bits256)
        let recoveryKey = SyncRecoveryKey.random()
        let recovery = recoveryKeys(recoveryKey)
        return try Creation(
            kdf: kdf,
            authKey: keys.authKey.withUnsafeBytes { Data($0) },
            wrappedAccountKey: wrap(accountKey, with: keys.wrapKey),
            wrappedVaultRootKey: VaultCrypto.wrapRootKey(vaultRootKey, with: keys.wrapKey),
            recoveryAuthKey: recovery.authKey.withUnsafeBytes { Data($0) },
            recoveryWrappedAccountKey: wrap(accountKey, with: recovery.wrapKey),
            recoveryWrappedVaultRootKey: VaultCrypto.wrapRootKey(vaultRootKey, with: recovery.wrapKey),
            secretKey: secretKey,
            accountKey: accountKey,
            vaultRootKey: vaultRootKey,
            recoveryKey: recoveryKey,
        )
    }
}
