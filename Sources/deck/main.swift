import Foundation
import DeckProtocol

// deck CLI: passes the arguments to the app as is and prints the result. The app owns the command list and descriptions (`deck help`).

func connectSocket() -> Int32? {
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    guard fd >= 0 else { return nil }
    let rc = deckWithSockaddr(path: DeckProtocol.socketPath) { connect(fd, $0, $1) }
    if rc == 0 { return fd }
    close(fd)
    return nil
}

func launchApp() {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    p.arguments = ["-g", "-b", DeckProtocol.bundleID]
    try? p.run()
    p.waitUntilExit()
}

var fd = connectSocket()
if fd == nil, let home = DeckProtocol.isolatedHome {
    // An isolated run does not wake the user's Deck instead. The app must be launched first with the same DECK_HOME.
    FileHandle.standardError.write("deck: no app is running with DECK_HOME (\(home.path)). Launch it first with `open -n -g --env DECK_HOME=\(home.path) deck.app`.\n".data(using: .utf8)!)
    exit(2)
}
if fd == nil {
    launchApp()
    for _ in 0..<100 {
        usleep(100_000)
        if let f = connectSocket() { fd = f; break }
    }
}
guard let fd else {
    FileHandle.standardError.write("deck: could not connect to the app. Check that deck.app is installed.\n".data(using: .utf8)!)
    exit(2)
}

var tv = timeval(tv_sec: 180, tv_usec: 0)
setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

/// Walks up the parent processes to find the agent that called the CLI (claude, codex …)
func detectAgent() -> String? {
    if let env = ProcessInfo.processInfo.environment["DECK_AGENT"], !env.isEmpty { return env }
    let known = ["claude", "codex", "cursor", "gemini", "kiro", "opencode", "aider"]
    var pid = getppid()
    for _ in 0..<12 where pid > 1 {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else { break }
        // The executable name is sometimes a version number (e.g. claude/versions/2.1.334), so check the full path too
        let comm = withUnsafeBytes(of: info.pbi_comm) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }.lowercased()
        var buf = [CChar](repeating: 0, count: 4096)
        let path = proc_pidpath(pid, &buf, UInt32(buf.count)) > 0 ? String(cString: buf).lowercased() : ""
        if let k = known.first(where: { comm.contains($0) || path.contains("/\($0)") }) { return k }
        pid = pid_t(info.pbi_ppid)
    }
    return nil
}

let args = Array(CommandLine.arguments.dropFirst())
let req = DeckProtocol.Request(args: args.isEmpty ? ["help"] : args, cwd: FileManager.default.currentDirectoryPath, agent: detectAgent())
var payload = try! JSONEncoder().encode(req)
payload.append(0x0A)
deckWriteAll(fd: fd, payload)

guard let line = deckReadLine(fd: fd),
      let res = try? JSONDecoder().decode(DeckProtocol.Response.self, from: line) else {
    FileHandle.standardError.write("deck: no response received (timed out or the app quit).\n".data(using: .utf8)!)
    exit(2)
}
close(fd)

let text = res.output.hasSuffix("\n") || res.output.isEmpty ? res.output : res.output + "\n"
if res.ok {
    FileHandle.standardOutput.write(text.data(using: .utf8)!)
    exit(0)
} else {
    FileHandle.standardError.write(("deck: " + text).data(using: .utf8)!)
    exit(1)
}
