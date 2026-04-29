import XCTest
@testable import ClaudeBarCore

final class PermissionHandlerTests: XCTestCase {
    func testEnqueueDeliversRequestToObserver() {
        let handler = PermissionHandler(timeout: 1.0)
        let exp = expectation(description: "observed")
        handler.onPendingChange = { requests in
            if requests.count == 1 {
                XCTAssertEqual(requests[0].event.sessionId, "s1")
                exp.fulfill()
            }
        }
        handler.enqueue(event: makeEvent(session: "s1")) { _ in }
        wait(for: [exp], timeout: 1)
    }

    func testResolveFiresCallback() {
        let handler = PermissionHandler(timeout: 5.0)
        let exp = expectation(description: "resolved")
        var requestId: UUID?
        handler.onPendingChange = { requests in
            if !requests.isEmpty { requestId = requests[0].id }
        }
        handler.enqueue(event: makeEvent(session: "s1")) { decision in
            XCTAssertEqual(decision, .allow)
            exp.fulfill()
        }
        // Give onPendingChange a chance to run on main queue.
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        XCTAssertNotNil(requestId)
        handler.resolve(id: requestId, decision: .allow)
        wait(for: [exp], timeout: 1)
        XCTAssertTrue(handler.pendingRequests.isEmpty)
    }

    func testTimeoutAutoAllows() {
        let handler = PermissionHandler(timeout: 0.1)
        let exp = expectation(description: "timed out")
        handler.enqueue(event: makeEvent(session: "s1")) { decision in
            XCTAssertEqual(decision, .allow)
            exp.fulfill()
        }
        wait(for: [exp], timeout: 1)
    }

    func testResolveOnlyFiresOnce() {
        let handler = PermissionHandler(timeout: 5.0)
        var count = 0
        var requestId: UUID?
        handler.onPendingChange = { requests in
            if !requests.isEmpty { requestId = requests[0].id }
        }
        handler.enqueue(event: makeEvent(session: "s1")) { _ in
            count += 1
        }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        handler.resolve(id: requestId, decision: .allow)
        handler.resolve(id: requestId, decision: .deny)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        XCTAssertEqual(count, 1)
    }

    func testResolveBLeavesAInQueue() {
        let handler = PermissionHandler(timeout: 5.0)
        var latestRequests: [PendingRequest] = []
        handler.onPendingChange = { latestRequests = $0 }

        handler.enqueue(event: makeEvent(session: "A")) { _ in }
        handler.enqueue(event: makeEvent(session: "B")) { _ in }
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
        XCTAssertEqual(Set(latestRequests.map { $0.event.sessionId }), ["A", "B"])

        guard let bId = latestRequests.first(where: { $0.event.sessionId == "B" })?.id else {
            XCTFail("could not find request B")
            return
        }
        handler.resolve(id: bId, decision: .allow)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))

        XCTAssertEqual(latestRequests.map { $0.event.sessionId }, ["A"])
    }

    private func makeEvent(session: String) -> HookEvent {
        let json = """
        {"hook_type":"PermissionRequest","session_id":"\(session)","cli_source":"claude","tool_name":"Bash"}
        """.data(using: .utf8)!
        return try! JSONDecoder().decode(HookEvent.self, from: json)
    }
}
