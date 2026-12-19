// Run only on the release Mac. Never include the signing secret in a build.
import Foundation
import CryptoKit

let fm = FileManager.default
let home = fm.homeDirectoryForCurrentUser
let folder = home.appendingPathComponent("Library/Application Support/Lion Slayer Release")
let secret = folder.appendingPathComponent("update.key")
let pin = URL(fileURLWithPath: "tools/macos/update.pub")
let args = CommandLine.arguments
if args.count == 2 && args[1] == "--init" {
    guard !fm.fileExists(atPath: pin.path), !fm.fileExists(atPath: secret.path) else {
        fatalError("Refusing to overwrite an existing signing key.")
    }
    try fm.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let key = Curve25519.Signing.PrivateKey()
    try key.rawRepresentation.write(to: secret, options: .withoutOverwriting)
    try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: secret.path)
    try key.publicKey.rawRepresentation.base64EncodedData().write(to: pin, options: .withoutOverwriting)
} else {
    guard args.count == 2 else { fatalError("Expected the release ZIP path.") }
    let key = try Curve25519.Signing.PrivateKey(rawRepresentation: Data(contentsOf: secret))
    guard try Data(contentsOf: pin) == key.publicKey.rawRepresentation.base64EncodedData() else {
        fatalError("This Mac does not have the matching signing key.")
    }
    let zip = URL(fileURLWithPath: args[1])
    let data = try Data(contentsOf: zip, options: .mappedIfSafe)
    let signature = try key.signature(for: data)
    guard key.publicKey.isValidSignature(signature, for: data) else { fatalError("Signature verification failed.") }
    try signature.base64EncodedData().write(to: zip.appendingPathExtension("sig"), options: .atomic)
}
