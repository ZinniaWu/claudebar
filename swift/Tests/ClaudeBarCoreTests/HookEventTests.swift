import XCTest
@testable import ClaudeBarCore

final class HookEventTests: XCTestCase {
    func testDecodePermissionRequest() throws {
        let json = """
        {
          "hook_type": "PermissionRequest",
          "session_id": "abc123",
          "tool_name": "Bash",
          "tool_use_id": "use_1",
          "tool_input": {"command": "ls"},
          "cli_source": "claude",
          "_tty": "/dev/ttys001",
          "_hook_version": "0.1.0",
          "_env": {"PWD": "/tmp"}
        }
        """.data(using: .utf8)!
        let event = try JSONDecoder().decode(HookEvent.self, from: json)
        XCTAssertEqual(event.hookType, "PermissionRequest")
        XCTAssertEqual(event.sessionId, "abc123")
        XCTAssertEqual(event.toolName, "Bash")
        XCTAssertEqual(event.cliSource, "claude")
        XCTAssertEqual(event.tty, "/dev/ttys001")
    }

    func testDecodeSessionStartMinimal() throws {
        let json = """
        {"hook_type": "SessionStart", "session_id": "s1", "cli_source": "claude"}
        """.data(using: .utf8)!
        let event = try JSONDecoder().decode(HookEvent.self, from: json)
        XCTAssertEqual(event.hookType, "SessionStart")
        XCTAssertNil(event.toolName)
    }
}
