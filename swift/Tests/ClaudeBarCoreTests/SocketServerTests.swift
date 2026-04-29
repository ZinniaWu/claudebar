import XCTest
import Darwin
@testable import ClaudeBarCore

final class SocketServerTests: XCTestCase {
    func testServerReceivesEventAndReplies() async throws {
        let tmp = shortTempSocketPath()
        let server = SocketServer(socketPath: tmp)

        let received = expectation(description: "event received")
        server.onEvent = { event, respond in
            XCTAssertEqual(event.hookType, "PermissionRequest")
            XCTAssertEqual(event.sessionId, "s1")
            respond(PermissionResponse(decision: .allow))
            received.fulfill()
        }

        try server.start()
        defer { server.stop() }

        let decision = try await connectAndExchange(
            socketPath: tmp,
            payload: #"{"hook_type":"PermissionRequest","session_id":"s1","cli_source":"claude"}"#
        )
        XCTAssertEqual(decision, "allow")
        await fulfillment(of: [received], timeout: 2)
    }

    func testServerRepliesWhenRespondCalledAsynchronously() async throws {
        let tmp = shortTempSocketPath()
        let server = SocketServer(socketPath: tmp)

        // Capture the respond closure so we can invoke it later.
        actor Box { var respond: ((PermissionResponse) -> Void)?
            func set(_ r: @escaping (PermissionResponse) -> Void) { respond = r }
            func call(_ r: PermissionResponse) { respond?(r) }
        }
        let box = Box()

        server.onEvent = { _, respond in
            Task { await box.set(respond) }
        }

        try server.start()
        defer { server.stop() }

        // Fire off the client in the background.
        async let decision = connectAndExchange(
            socketPath: tmp,
            payload: #"{"hook_type":"PermissionRequest","session_id":"s1","cli_source":"claude"}"#
        )

        // Wait long enough for the server to invoke onEvent and hand us the closure.
        try await Task.sleep(nanoseconds: 200_000_000)
        await box.call(PermissionResponse(decision: .allow))

        let result = try await decision
        XCTAssertEqual(result, "allow")
    }

    // Short temp socket path to avoid the 104-byte sun_path limit on macOS
    private func shortTempSocketPath() -> String {
        let dir = "/tmp/cb-\(UUID().uuidString.prefix(8))"
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        return "\(dir)/t.sock"
    }

    private func connectAndExchange(socketPath: String, payload: String) async throws -> String {
        try await Task.detached {
            let fd = socket(AF_UNIX, SOCK_STREAM, 0)
            XCTAssertGreaterThanOrEqual(fd, 0)
            defer { close(fd) }
            var addr = sockaddr_un()
            addr.sun_family = sa_family_t(AF_UNIX)
            _ = socketPath.withCString { src in
                withUnsafeMutablePointer(to: &addr.sun_path.0) { dst in
                    strncpy(dst, src, 103)
                }
            }
            let size = socklen_t(MemoryLayout<sockaddr_un>.size)
            let result = withUnsafePointer(to: &addr) { ptr -> Int32 in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { p in
                    Darwin.connect(fd, p, size)
                }
            }
            XCTAssertEqual(result, 0, "connect failed with errno \(errno)")

            let data = (payload + "\n").data(using: .utf8)!
            _ = data.withUnsafeBytes { send(fd, $0.baseAddress, data.count, 0) }
            var buf = [UInt8](repeating: 0, count: 256)
            let n = recv(fd, &buf, buf.count, 0)
            XCTAssertGreaterThan(n, 0, "recv returned \(n), errno \(errno)")
            let resp = String(bytes: buf.prefix(Int(n)), encoding: .utf8) ?? ""
            let trimmed = resp.trimmingCharacters(in: .whitespacesAndNewlines)
            let obj = try JSONSerialization.jsonObject(with: Data(trimmed.utf8)) as! [String: String]
            return obj["decision"]!
        }.value
    }
}
