import XCTest
@testable import ClaudeBarCore

final class SessionStoreTests: XCTestCase {
    func testSessionStartAdds() {
        let store = SessionStore()
        store.handle(event: makeEvent(type: "SessionStart", session: "abc"))
        XCTAssertEqual(store.activeSessions.count, 1)
        XCTAssertEqual(store.activeSessions.first?.id, "abc")
    }

    func testSessionEndRemoves() {
        let store = SessionStore()
        store.handle(event: makeEvent(type: "SessionStart", session: "abc"))
        store.handle(event: makeEvent(type: "SessionEnd", session: "abc"))
        XCTAssertEqual(store.activeSessions.count, 0)
    }

    func testOtherEventUpdatesTimestamp() {
        let store = SessionStore()
        store.handle(event: makeEvent(type: "SessionStart", session: "abc"))
        let t1 = store.activeSessions.first!.lastActivity
        Thread.sleep(forTimeInterval: 0.02)
        store.handle(event: makeEvent(type: "PreToolUse", session: "abc"))
        let t2 = store.activeSessions.first!.lastActivity
        XCTAssertGreaterThan(t2, t1)
    }

    func testOrderingByLastActivityDescending() {
        let store = SessionStore()
        store.handle(event: makeEvent(type: "SessionStart", session: "A"))
        Thread.sleep(forTimeInterval: 0.02)
        store.handle(event: makeEvent(type: "SessionStart", session: "B"))
        let ids = store.activeSessions.map { $0.id }
        XCTAssertEqual(ids, ["B", "A"])
    }

    func testSessionStartPreservesExistingTTY() {
        let store = SessionStore()
        let firstJson = """
        {"hook_type":"SessionStart","session_id":"abc","cli_source":"claude","_tty":"/dev/ttys003"}
        """.data(using: .utf8)!
        let first = try! JSONDecoder().decode(HookEvent.self, from: firstJson)
        store.handle(event: first)
        XCTAssertEqual(store.activeSessions.first?.tty, "/dev/ttys003")

        // Second SessionStart without tty should preserve the existing value.
        store.handle(event: makeEvent(type: "SessionStart", session: "abc"))
        XCTAssertEqual(store.activeSessions.first?.tty, "/dev/ttys003")
    }

    private func makeEvent(type: String, session: String) -> HookEvent {
        let json = """
        {"hook_type":"\(type)","session_id":"\(session)","cli_source":"claude"}
        """.data(using: .utf8)!
        return try! JSONDecoder().decode(HookEvent.self, from: json)
    }
}
