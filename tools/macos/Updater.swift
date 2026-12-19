import Foundation
import CryptoKit
import AppKit

private let fm = FileManager.default
private let repo = "colinskiis/lionslayer"
private let asset = "Lion-Slayer-macOS.zip"
private let bundleID = "com.colinmacleod.lionslayer"

struct UpdateError: Error {
    let message: String
    init(_ message: String) { self.message = message }
}

private func send(_ state: String, _ detail: String = "", notes: String = "") {
    let line = try! JSONEncoder().encode(["state": state, "detail": detail, "notes": notes])
    FileHandle.standardOutput.write(line + Data([10]))
}

struct Release: Decodable {
    let tag_name: String
    let body: String?
    let prerelease: Bool
    let draft: Bool
    struct Asset: Decodable { let name: String }
    let assets: [Asset]

    func newer(than current: String) throws -> String? {
        func parts(_ version: String) throws -> [Int] {
            let numbers = version.split(separator: ".", omittingEmptySubsequences: false).compactMap { Int($0) }
            guard numbers.count == 3, numbers.allSatisfy({ $0 >= 0 }),
                  numbers.map(String.init).joined(separator: ".") == version else {
                throw UpdateError("Unrecognized release version. No changes made.")
            }
            return numbers
        }
        guard !draft, !prerelease, tag_name.hasPrefix("v") else { return nil }
        let target = String(tag_name.dropFirst())
        guard try parts(current).lexicographicallyPrecedes(parts(target)) else { return nil }
        let files = assets.map { $0.name }
        guard files.contains(asset), files.contains(asset + ".sig") else {
            throw UpdateError("This release has no signed Mac update yet. Try again later.")
        }
        return target
    }
}

private func checkHTTP(_ response: URLResponse) throws {
    guard let result = response as? HTTPURLResponse, result.statusCode == 200,
          result.url?.scheme == "https" else {
        throw UpdateError("GitHub couldn’t provide the update. Try again later.")
    }
}

private final class Progress: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    var last = -1
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {}
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let percent = Int(100.0 * Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))
        if percent > last {
            last = percent
            send("progress", "Downloading… \(percent)%")
        }
    }
}

func verify(_ zip: URL, signature: Data, pin: String) throws {
    guard let raw = Data(base64Encoded: pin),
          let key = try? Curve25519.Signing.PublicKey(rawRepresentation: raw),
          let sig = Data(base64Encoded: signature),
          try key.isValidSignature(sig, for: Data(contentsOf: zip, options: .mappedIfSafe)) else {
        throw UpdateError("The update signature is invalid. Your game hasn’t changed.")
    }
}

private func run(_ tool: String, _ args: [String]) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: tool)
    process.arguments = args
    try process.run()
    process.waitUntilExit()
    if process.terminationStatus != 0 { throw UpdateError("Couldn’t complete \(tool).") }
}

func prepare(zip: URL, signature: Data, pin: String, version: String, folder: URL) throws -> URL {
    try verify(zip, signature: signature, pin: pin)
    try run("/usr/bin/ditto", ["-x", "-k", zip.path, folder.path])
    let next = folder.appendingPathComponent("Lion Slayer.app")
    guard let info = Bundle(url: next)?.infoDictionary,
          info["CFBundleIdentifier"] as? String == bundleID,
          info["CFBundleShortVersionString"] as? String == version,
          info["LionUpdateKey"] as? String == pin,
          fm.isExecutableFile(atPath: next.appendingPathComponent("Contents/MacOS/LionUpdater").path) else {
        throw UpdateError("The download doesn’t match the expected Lion Slayer version.")
    }
    try run("/usr/bin/codesign", ["--verify", "--deep", "--strict", next.path])
    return next
}

func swap(_ first: URL, _ second: URL) throws {
    guard renamex_np(first.path, second.path, UInt32(RENAME_SWAP)) == 0 else {
        throw UpdateError("Couldn’t replace Lion Slayer. Check write access to Applications.")
    }
}

#if !TESTING
@main struct Updater {
    static func main() async {
        signal(SIGPIPE, SIG_IGN)
        let parent = getppid()
        let app = URL(fileURLWithPath: CommandLine.arguments[0]).resolvingSymlinksInPath()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        var restarting = false
        do {
            guard app.path == "/Applications/Lion Slayer.app",
                  let info = Bundle(url: app)?.infoDictionary,
                  info["CFBundleIdentifier"] as? String == bundleID,
                  let current = info["CFBundleShortVersionString"] as? String,
                  let pin = info["LionUpdateKey"] as? String else {
                throw UpdateError("Move Lion Slayer.app to Applications to enable updates.")
            }
            let session = URLSession(configuration: .ephemeral)
            let latest = URL(string: "https://api.github.com/repos/\(repo)/releases/latest")!
            let (data, response) = try await session.data(for: URLRequest(url: latest, timeoutInterval: 20))
            try checkHTTP(response)
            let release = try JSONDecoder().decode(Release.self, from: data)
            guard let version = try release.newer(than: current) else {
                send("current", "You’re up to date.")
                return
            }
            let notes = String((release.body ?? "").prefix(3000))
            send("available", version, notes: notes)
            guard readLine() == "install", getppid() == parent else { return }
            let folder = app.deletingLastPathComponent().appendingPathComponent(".lion-update-" + UUID().uuidString)
            try fm.createDirectory(at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            defer { try? fm.removeItem(at: folder) }
            let link = URL(string: "https://github.com/\(repo)/releases/download/v\(version)/\(asset)")!
            let (sig, sigResponse) = try await session.data(from: link.appendingPathExtension("sig"))
            try checkHTTP(sigResponse)
            let (temp, zipResponse) = try await session.download(from: link, delegate: Progress())
            try checkHTTP(zipResponse)
            let zip = folder.appendingPathComponent(asset)
            try fm.moveItem(at: temp, to: zip)
            send("progress", "Verifying and preparing the update…")
            let next = try prepare(zip: zip, signature: sig, pin: pin, version: version, folder: folder)
            guard getppid() == parent else { return }
            send("ready", "Restarting…")
            guard readLine() == "restart" else { return }
            restarting = true
            for _ in 0..<150 where getppid() == parent {
                try await Task.sleep(nanoseconds: 100_000_000)
            }
            guard getppid() != parent else { throw UpdateError("The game is still running. Please retry.") }
            try swap(app, next)
            do {
                try run("/usr/bin/open", [app.path])
            } catch {
                try swap(app, next)
                throw error
            }
        } catch {
            let reason = (error as? UpdateError)?.message ?? error.localizedDescription
            if restarting {
                if getppid() != parent { try? run("/usr/bin/open", [app.path]) }
                let alert = NSAlert()
                alert.messageText = "Lion Slayer couldn’t finish updating"
                alert.informativeText = reason
                alert.runModal()
            } else {
                send("error", reason)
            }
        }
    }
}
#endif
