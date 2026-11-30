import Foundation

public nonisolated extension OneTimeCode {
    /// The code of a `totp` credential; nil if it isn't readable.
    init?(credential entry: VaultEntry) {
        guard let secret = try? Base32.decode(entry.string("secret")) else {
            return nil
        }
        let algorithm = OneTimeCode.Algorithm(rawValue: entry.string("algorithm")) ?? .sha1
        guard var code = try? OneTimeCode(
            secret: secret,
            algorithm: algorithm,
            digits: entry.integer("digits") ?? 6,
            period: entry.integer("period") ?? 30,
        ) else {
            return nil
        }
        code.issuer = entry.string("issuer").isEmpty ? nil : entry.string("issuer")
        self = code
    }
}
