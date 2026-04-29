import Foundation
import Darwin

public final class SocketServer: @unchecked Sendable {
    public typealias EventHandler = (HookEvent, @escaping (PermissionResponse) -> Void) -> Void

    public var onEvent: EventHandler?
    private let socketPath: String
    private var listenFd: Int32 = -1
    private let acceptQueue = DispatchQueue(label: "claudebar.socket.accept")
    private let workerQueue = DispatchQueue(label: "claudebar.socket.worker", attributes: .concurrent)
    private var running = false

    public init(socketPath: String) {
        self.socketPath = socketPath
    }

    public func start() throws {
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
                _ = strncpy(dst, src, 104)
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
        defer { close(fd) }
        var buffer = Data()
        var tmp = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = read(fd, &tmp, tmp.count)
            if n <= 0 { break }
            buffer.append(contentsOf: tmp.prefix(n))
            if let newlineIdx = buffer.firstIndex(of: 0x0A) {
                let line = buffer.subdata(in: 0..<newlineIdx)
                do {
                    let event = try JSONDecoder().decode(HookEvent.self, from: line)
                    onEvent?(event) { response in
                        self.sendResponse(response, to: fd)
                    }
                } catch {
                    sendResponse(PermissionResponse(decision: .allow), to: fd)
                }
                return
            }
            if buffer.count > 1_000_000 { return }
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

public enum SocketError: Error {
    case create(Int32)
    case bind(Int32)
    case listen(Int32)
}
