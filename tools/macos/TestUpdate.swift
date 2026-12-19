import Foundation
import CryptoKit

@main struct TestUpdate {
    static func main() throws {
        let files = ["Lion-Slayer-macOS.zip", "Lion-Slayer-macOS.zip.sig"].map { Release.Asset(name: $0) }
        func release(_ version: String, preview: Bool = false, signed: Bool = true) -> Release {
            Release(tag_name: version, body: nil, prerelease: preview, draft: false,
                    assets: signed ? files : [files[0]])
        }
        func reject(_ block: () throws -> Void) throws {
            do { try block(); fatalError("Unexpectedly accepted invalid input") }
            catch is UpdateError {}
        }
        let newer = try release("v1.10.0").newer(than: "1.9.9")
        let older = try release("v1.5.0").newer(than: "1.6.6")
        let same = try release("v1.6.6").newer(than: "1.6.6")
        let beta = try release("v2.0.0", preview: true).newer(than: "1.6.6")
        precondition(newer == "1.10.0" && older == nil && same == nil && beta == nil)
        try reject { _ = try release("v2.0.0", signed: false).newer(than: "1.6.6") }
        try reject { _ = try release("v2.0.0/bad").newer(than: "1.6.6") }
        let fm = FileManager.default
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: folder) }
        let sample = folder.appendingPathComponent("sample")
        let key = Curve25519.Signing.PrivateKey()
        let pin = key.publicKey.rawRepresentation.base64EncodedString()
        let contents = Data("original".utf8)
        let signature = try key.signature(for: contents).base64EncodedData()
        try contents.write(to: sample)
        try verify(sample, signature: signature, pin: pin)
        try Data("modified".utf8).write(to: sample)
        try reject { try verify(sample, signature: signature, pin: pin) }
        print("Release selection and tamper checks passed.")
    }
}
