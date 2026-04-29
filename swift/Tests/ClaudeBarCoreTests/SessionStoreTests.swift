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

    private func makeEvent(type: String, session: String) -> HookEvent {
        let json = """
        {"hook_type":"\(type)","session_id":"\(session)","cli_source":"claude"}
        """.data(using: .utf8)!
        return try! JSONDecoder().decode(HookEvent.self, from: json)
    }
}
