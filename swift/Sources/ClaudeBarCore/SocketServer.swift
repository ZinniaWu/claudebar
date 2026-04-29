import Foundation
import Darwin

public final class SocketServer: @unchecked Sendable {
    public typealias EventHandler = (HookEvent, @escaping (PermissionResponse) -> Void) -> Void

    public var onEvent: EventHandler?
    private let socketPath: String
    // State mutated across queues: accept loop reads, start/stop writes.
    // Protected by `stateLock`.
    private let stateLock = NSLock()
    private var _listenFd: Int32 = -1
    private var _running = false
    private let acceptQueue = DispatchQueue(label: "claudebar.socket.accept")
    private let workerQueue = DispatchQueue(label: "claudebar.socket.worker", attributes: .concurrent)

    private var listenFd: Int32 {
        get { stateLock.lock(); defer { stateLock.unlock() }; return _listenFd }
        set { stateLock.lock(); defer { stateLock.unlock() }; _listenFd = newValue }
    }

    private var running: Bool {
        get { stateLock.lock(); defer { stateLock.unlock() }; return _running }
        set { stateLock.lock(); defer { stateLock.unlock() }; _running = newValue }
    }

    public init(socketPath: String) {
        self.socketPath = socketPath
    }

    public func start() throws {
        precondition(socketPath.utf8.count < 104, "socket path exceeds sun_path limit (104)")
        try FileManager.default.createDirectory(
            at: URL(fileURLWithPath: socketPath).deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        _ = unlink(socketPath)

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw SocketError.create(errno) }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        socketPath.withCString { src in
            withUnsafeMutablePointer(to: &addr.sun_path.0) { dst in
                _ = strncpy(dst, src, 103)
            }
        }
        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        let bindResult = withUnsafePointer(to: &addr) { ptr -> Int32 in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { p in
                Darwin.bind(fd, p, size)
            }
        }
        if bindResult != 0 {
            let err = errno
            close(fd)
            throw SocketError.bind(err)
        }

        chmod(socketPath, 0o600)

        if listen(fd, 32) != 0 {
            let err = errno
            close(fd)
            _ = unlink(socketPath)
            throw SocketError.listen(err)
        }

        listenFd = fd
        running = true
        acceptQueue.async { [weak self] in self?.acceptLoop() }
    }

    public func stop() {
        running = false
        if listenFd >= 0 {
            close(listenFd)
            listenFd = -1
        }
        _ = unlink(socketPath)
    }

    private func acceptLoop() {
        while running {
            let clientFd = accept(listenFd, nil, nil)
            if clientFd < 0 {
                if !running { return }
                continue
            }
            workerQueue.async { [weak self] in
                self?.handleConnection(fd: clientFd)
            }
        }
    }

    private func handleConnection(fd: Int32) {
        var buffer = Data()
        var tmp = [UInt8](repeating: 0, count: 4096)

        // Guard against leaks: if the handler never invokes respond, we'll
        // auto-close after 120s with an "allow" default.
        let responded = ResponseGate()

        let respond: (PermissionResponse) -> Void = { [weak self] response in
            guard responded.tryMark() else { return }
            self?.sendResponse(response, to: fd)
            close(fd)
        }

        // Safety net: if no one responds within 120s, send allow and close.
        workerQueue.asyncAfter(deadline: .now() + 120) {
            if !responded.isMarked {
                respond(PermissionResponse(decision: .allow))
            }
        }

        while true {
            let n = read(fd, &tmp, tmp.count)
            if n <= 0 {
                // peer closed or error before we got a full line
                respond(PermissionResponse(decision: .allow))
                return
            }
            buffer.append(contentsOf: tmp.prefix(n))
            if let newlineIdx = buffer.firstIndex(of: 0x0A) {
                let line = buffer.subdata(in: 0..<newlineIdx)
                do {
                    let event = try JSONDecoder().decode(HookEvent.self, from: line)
                    if let handler = onEvent {
                        handler(event, respond)
                    } else {
                        respond(PermissionResponse(decision: .allow))
                    }
                } catch {
                    respond(PermissionResponse(decision: .allow))
                }
                return
            }
            if buffer.count > 1_000_000 {
                respond(PermissionResponse(decision: .allow))
                return
            }
        }
    }

    private func sendResponse(_ response: PermissionResponse, to fd: Int32) {
        guard var data = try? JSONEncoder().encode(response) else { return }
        data.append(0x0A)
        _ = data.withUnsafeBytes { ptr in
            write(fd, ptr.baseAddress, data.count)
        }
    }
}

/// Ensures a single response is sent per connection, thread-safely.
private final class ResponseGate: @unchecked Sendable {
    private let lock = NSLock()
    private var marked = false

    var isMarked: Bool {
        lock.lock()
        defer { lock.unlock() }
        return marked
    }

    /// Returns true exactly once — for the first caller to acquire the gate.
    func tryMark() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if marked { return false }
        marked = true
        return true
    }
}

public enum SocketError: Error {
    case create(Int32)
    case bind(Int32)
    case listen(Int32)
}
