// Checks an update's signature with the public key that the published app holds (SUPublicEDKey): signed with another key,
// the update would be refused by every installed copy. Run by scripts/release.sh, before anything is published.
//
//   xcrun swift scripts/verify-update.swift <public key> <signature> <file>
import CryptoKit
import Foundation

let arguments = CommandLine.arguments
guard arguments.count == 4,
      let key = Data(base64Encoded: arguments[1]),
      let signature = Data(base64Encoded: arguments[2]),
      let file = try? Data(contentsOf: URL(filePath: arguments[3]), options: .mappedIfSafe),
      let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: key),
      publicKey.isValidSignature(signature, for: file)
else {
    exit(1)
}
