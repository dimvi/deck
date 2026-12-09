import Foundation
import DeckProtocol

/// Unix socket server. For each connection it reads one request line, runs the command on the main actor, and writes one response line.
final class ControlServer: @unchecked Sendable {
    private let registry: CommandRegistry
    private var fd: Int32 = -1
    private let queue = DispatchQueue(label: "deck.control", attributes: .concurrent)

    init(registry: CommandRegistry) { self.registry = registry }

    func start() {
        let path = DeckProtocol.socketPath
        try? FileManager.default.createDirectory(at: DeckProtocol.supportDirectory, withIntermediateDirectories: true)
        unlink(path)
        fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return }
        let rc = deckWithSockaddr(path: path) { bind(fd, $0, $1) }
        guard rc == 0, listen(fd, 16) == 0 else { NSLog("deck: could not open socket \(errno)"); return }
        chmod(path, 0o600)
        let listenFD = fd
        queue.async { [weak self] in
            while true {
                let c = accept(listenFD, nil, nil)
                if c < 0 { if errno == EINTR { continue } else { break } }
                self?.queue.async { self?.handle(c) }
            }
        }
    }

    func stop() {
        if fd >= 0 { close(fd); fd = -1 }
        unlink(DeckProtocol.socketPath)
    }

    private func handle(_ c: Int32) {
        defer { close(c) }
        var nosig: Int32 = 1
        setsockopt(c, SOL_SOCKET, SO_NOSIGPIPE, &nosig, socklen_t(MemoryLayout<Int32>.size))
        guard let line = deckReadLine(fd: c), let req = try? JSONDecoder().decode(DeckProtocol.Request.self, from: line) else { return }
        let sem = DispatchSemaphore(value: 0)
        var response = DeckProtocol.Response(ok: false, output: "No response")
        let registry = self.registry
        Task { @MainActor in
            response = await registry.run(req)
            sem.signal()
        }
        sem.wait()
        var data = (try? JSONEncoder().encode(response)) ?? Data()
        data.append(0x0A)
        deckWriteAll(fd: c, data)
    }
}
