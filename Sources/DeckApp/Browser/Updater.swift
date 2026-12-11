import AppKit
import CryptoKit
import DeckProtocol
import Security

/// Checks GitHub Releases for a newer Deck and installs it in place: download, verify, swap the app bundle, relaunch.
/// The check runs when Deck becomes active, at most once an hour; Deck → Check for Updates… runs it right away.
@MainActor @Observable
final class Updater {
    static let shared = Updater()

    struct Release: Equatable {
        let version: String
        let zip: URL
        let checksum: URL
    }

    enum Phase: Equatable {
        case idle
        case downloading(Double)
        case installing
        case failed(String)
    }

    private(set) var available: Release?
    private(set) var phase: Phase = .idle
    @ObservationIgnored private var lastCheck: Date?
    @ObservationIgnored private var checking = false

    static let repo = "dimvi/deck"
    static let checkInterval: TimeInterval = 3600
    static var currentVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }

    /// An isolated run (DECK_HOME) is for tests: it never checks, and never replaces the user's app.
    var enabled: Bool { DeckProtocol.isolatedHome == nil }

    // MARK: Checking

    /// Called whenever Deck becomes active. Quiet: a failed check shows nothing.
    func checkIfDue() {
        guard enabled, !checking, phase == .idle else { return }
        if let last = lastCheck, Date().timeIntervalSince(last) < Self.checkInterval { return }
        Task { _ = try? await check() }
    }

    /// Deck → Check for Updates…: checks now and says the result when there is nothing to install.
    func checkNow() {
        guard enabled, !checking else { return }
        Task {
            do {
                if try await check() != nil {
                    Browser.shared.sidebarVisible = true
                } else {
                    Self.alert(L("Deck is up to date"), L("Version %@ is the latest.", Self.currentVersion))
                }
            } catch {
                Self.alert(L("Couldn’t check for updates"), Self.message(error))
            }
        }
    }

    private struct GitHubRelease: Decodable {
        struct Asset: Decodable {
            let name: String
            let browser_download_url: URL
        }
        let tag_name: String
        let draft: Bool
        let prerelease: Bool
        let assets: [Asset]
    }

    private func check() async throws -> Release? {
        checking = true
        defer { checking = false }
        lastCheck = Date()
        var req = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 15
        let (data, response) = try await URLSession.shared.data(for: req)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw UpdateError(L("GitHub didn’t answer the update check. Try again later.")) }
        let info = try JSONDecoder().decode(GitHubRelease.self, from: data)
        let version = info.tag_name.hasPrefix("v") ? String(info.tag_name.dropFirst()) : info.tag_name
        // A download or install already under way keeps the release it started with
        guard phase == .idle || available == nil else { return available }
        guard !info.draft, !info.prerelease, Self.isNewer(version, than: Self.currentVersion),
              let zip = info.assets.first(where: { $0.name == "Deck-\(version)-macos-arm64.zip" }),
              let sum = info.assets.first(where: { $0.name == zip.name + ".sha256" })
        else {
            available = nil
            return nil
        }
        let release = Release(version: version, zip: zip.browser_download_url, checksum: sum.browser_download_url)
        if release != available {
            available = release
            phase = .idle
        }
        return release
    }

    /// Compares dotted version numbers: 0.10.0 is newer than 0.9.3.
    static func isNewer(_ a: String, than b: String) -> Bool {
        let x = a.split(separator: ".").map { Int($0) ?? 0 }
        let y = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
            if l != r { return l > r }
        }
        return false
    }

    // MARK: Installing

    /// Downloads and verifies the update, then quits. A helper waits for this process to exit,
    /// swaps the app bundle and opens the new one, so the old binary can never keep running.
    func install() {
        guard enabled, let release = available else { return }
        switch phase {
        case .downloading, .installing: return
        case .idle, .failed: break
        }
        phase = .downloading(0)
        Task {
            do {
                let app = try await prepare(release)
                phase = .installing
                try relaunch(into: app)
            } catch {
                phase = .failed(Self.message(error))
            }
        }
    }

    /// Returns the verified new deck.app, unpacked next to the running one so the final swap is a rename on the same volume.
    private func prepare(_ release: Release) async throws -> URL {
        let fm = FileManager.default
        let current = Bundle.main.bundleURL
        let parent = current.deletingLastPathComponent()
        guard fm.isWritableFile(atPath: parent.path), fm.isWritableFile(atPath: current.path) else {
            throw UpdateError(L("Deck can’t write to %@. Download the update from GitHub and replace the app yourself.", parent.path))
        }
        guard let ownCertificate = Self.signingCertificate(current) else {
            throw UpdateError(L("This copy of Deck isn’t signed, so the update can’t be verified."))
        }

        let staging = parent.appendingPathComponent(".deck-update-\(release.version)")
        try? fm.removeItem(at: staging)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        do {
            let zip = staging.appendingPathComponent(release.zip.lastPathComponent)
            try await download(release.checksum, to: staging.appendingPathComponent("checksum"), progress: false)
            try await download(release.zip, to: zip, progress: true)

            let expected = try String(contentsOf: staging.appendingPathComponent("checksum"), encoding: .utf8)
                .split(whereSeparator: \.isWhitespace).first.map { $0.lowercased() }
            let actual = SHA256.hash(data: try Data(contentsOf: zip)).map { String(format: "%02x", $0) }.joined()
            guard let expected, expected == actual else { throw UpdateError(L("The download didn’t match its checksum.")) }

            try await Self.run("/usr/bin/ditto", ["-x", "-k", zip.path, staging.path])
            try? fm.removeItem(at: zip)
            let app = staging.appendingPathComponent("deck.app")
            guard let bundle = Bundle(url: app), bundle.bundleIdentifier == Bundle.main.bundleIdentifier,
                  bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String == release.version
            else { throw UpdateError(L("The downloaded file isn’t the expected version of Deck.")) }
            guard Self.signingCertificate(app) == ownCertificate else {
                throw UpdateError(L("The update isn’t signed with the same certificate as this copy of Deck."))
            }
            try? await Self.run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", app.path])
            return app
        } catch {
            try? fm.removeItem(at: staging)
            throw error
        }
    }

    private func download(_ url: URL, to dest: URL, progress: Bool) async throws {
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            var observation: NSKeyValueObservation?
            let task = URLSession.shared.downloadTask(with: url) { tmp, response, error in
                observation?.invalidate()
                if let error { c.resume(throwing: error); return }
                guard let tmp, (response as? HTTPURLResponse)?.statusCode == 200 else {
                    c.resume(throwing: UpdateError(L("The download failed. Try again later.")))
                    return
                }
                do {
                    try? FileManager.default.removeItem(at: dest)
                    try FileManager.default.moveItem(at: tmp, to: dest)
                    c.resume()
                } catch {
                    c.resume(throwing: error)
                }
            }
            if progress {
                observation = task.progress.observe(\.fractionCompleted) { p, _ in
                    let f = p.fractionCompleted
                    Task { @MainActor in
                        if case .downloading = Updater.shared.phase { Updater.shared.phase = .downloading(f) }
                    }
                }
            }
            task.resume()
        }
    }

    /// Hands the swap to /bin/sh and quits. The helper waits until this process is gone, moves the old bundle aside,
    /// moves the new one in (putting the old one back if that fails), and opens whichever is in place.
    private func relaunch(into app: URL) throws {
        let script = """
        pid=$1; new=$2; dest=$3; old="$dest.old-$$"
        while /bin/kill -0 "$pid" 2>/dev/null; do /bin/sleep 0.1; done
        if /bin/mv "$dest" "$old"; then
          if /bin/mv "$new" "$dest"; then /bin/rm -rf "$old"; else /bin/mv "$old" "$dest"; fi
        fi
        /bin/rm -rf "$(/usr/bin/dirname "$new")"
        exec /usr/bin/open "$dest"
        """
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", script, "deck-update", String(getpid()), app.path, Bundle.main.bundleURL.path]
        try p.run()
        NSApp.terminate(nil)
    }

    // MARK: Helpers

    /// The leaf certificate of a validly signed bundle; nil when it is unsigned, ad hoc signed or broken.
    private static func signingCertificate(_ url: URL) -> Data? {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code else { return nil }
        let check = SecCSFlags(rawValue: UInt32(kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate))
        guard SecStaticCodeCheckValidity(code, check, nil) == errSecSuccess else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let certs = (info as? [String: Any])?[kSecCodeInfoCertificates as String] as? [SecCertificate],
              let leaf = certs.first
        else { return nil }
        return SecCertificateCopyData(leaf) as Data
    }

    private static func run(_ tool: String, _ args: [String]) async throws {
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            let p = Process()
            p.executableURL = URL(fileURLWithPath: tool)
            p.arguments = args
            p.terminationHandler = { p in
                if p.terminationStatus == 0 { c.resume() } else { c.resume(throwing: UpdateError(L("The downloaded file isn’t the expected version of Deck."))) }
            }
            do { try p.run() } catch { c.resume(throwing: error) }
        }
    }

    private static func message(_ error: Error) -> String {
        (error as? UpdateError)?.message ?? error.localizedDescription
    }

    private static func alert(_ title: String, _ text: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        a.runModal()
    }
}

struct UpdateError: Error {
    let message: String
    init(_ message: String) { self.message = message }
}
