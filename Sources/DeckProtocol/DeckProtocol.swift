import Foundation

/// Protocol between the app and the CLI: one JSON request line and one JSON response line over a unix socket.
public enum DeckProtocol {
    public static let bundleID = "dev.deck.browser"

    /// ~/Library/Application Support/deck. Uses the DECK_HOME folder instead if that environment variable is set.
    public static var supportDirectory: URL {
        if let home = isolatedHome { return home }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("deck", isDirectory: true)
    }

    /// Isolated run for development and testing. An app given DECK_HOME keeps its own sessions, cookies, socket, keychain items, and window position, sharing none with the user's Deck.
    /// The CLI attaches to that app when given the same DECK_HOME.
    public static var isolatedHome: URL? {
        guard let p = ProcessInfo.processInfo.environment["DECK_HOME"], !p.isEmpty else { return nil }
        return URL(fileURLWithPath: (p as NSString).expandingTildeInPath, isDirectory: true)
    }

    /// For isolated runs the socket lives in the user's temp folder, so a long DECK_HOME path cannot exceed the unix socket address limit (104 bytes)
    public static var socketPath: String {
        guard let home = isolatedHome else { return supportDirectory.appendingPathComponent("deck.sock").path }
        var buf = [CChar](repeating: 0, count: 1024)
        let tmp = confstr(_CS_DARWIN_USER_TEMP_DIR, &buf, buf.count) > 0 ? String(cString: buf) : NSTemporaryDirectory()
        return (tmp as NSString).appendingPathComponent("deck-\(isolationKey(home)).sock")
    }

    /// A short name unique to each isolated run (hash of the DECK_HOME path)
    public static func isolationKey(_ home: URL) -> String {
        var h: UInt64 = 1469598103934665603
        for b in home.standardizedFileURL.path.utf8 { h = (h ^ UInt64(b)) &* 1099511628211 }
        return String(h, radix: 16)
    }

    public struct Request: Codable {
        public var args: [String]
        public var cwd: String
        /// Name of the agent that called the CLI (claude, codex …). Shown in the sidebar.
        public var agent: String?
        public init(args: [String], cwd: String, agent: String?) { self.args = args; self.cwd = cwd; self.agent = agent }
    }

    public struct Response: Codable {
        public var ok: Bool
        public var output: String
        public init(ok: Bool, output: String) { self.ok = ok; self.output = output }
    }
}

/// Reads one newline-terminated line from a connected socket.
public func deckReadLine(fd: Int32, limit: Int = 64 << 20) -> Data? {
    var data = Data()
    var buf = [UInt8](repeating: 0, count: 65536)
    while data.count < limit {
        let n = read(fd, &buf, buf.count)
        if n <= 0 { break }
        if let i = buf[0..<n].firstIndex(of: 0x0A) {
            data.append(contentsOf: buf[0..<i])
            return data
        }
        data.append(contentsOf: buf[0..<n])
    }
    return data.isEmpty ? nil : data
}

public func deckWriteAll(fd: Int32, _ data: Data) {
    data.withUnsafeBytes { raw in
        var off = 0
        while off < raw.count {
            let n = write(fd, raw.baseAddress!.advanced(by: off), raw.count - off)
            if n <= 0 { return }
            off += n
        }
    }
}

/// Fills a sockaddr_un and passes it to fn.
public func deckWithSockaddr<T>(path: String, _ fn: (UnsafePointer<sockaddr>, socklen_t) -> T) -> T {
    var addr = sockaddr_un()
    addr.sun_family = sa_family_t(AF_UNIX)
    let bytes = Array(path.utf8CString)
    withUnsafeMutableBytes(of: &addr.sun_path) { dst in
        for (i, b) in bytes.prefix(dst.count - 1).enumerated() { dst[i] = UInt8(bitPattern: b) }
    }
    return withUnsafePointer(to: &addr) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { fn($0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
    }
}
