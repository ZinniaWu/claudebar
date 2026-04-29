import XCTest
@testable import ClaudeBarCore

final class HookInstallerTests: XCTestCase {
    func testInstallsAll15Events() throws {
        let dir = try makeTempDir()
        let settings = dir.appendingPathComponent("settings.json")
        let installer = HookInstaller(settingsPath: settings, hookBinaryPath: "/home/me/.claudebar/bin/cb-hook")
        try installer.install()
        let data = try Data(contentsOf: settings)
        let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]
        let hooks = json["hooks"] as! [String: Any]
        let expected = HookInstaller.supportedEvents
        XCTAssertEqual(Set(hooks.keys), Set(expected))
    }

    func testMergesExistingUserHooks() throws {
        let dir = try makeTempDir()
        let settings = dir.appendingPathComponent("settings.json")
        let existing = """
        {
          "env": {"FOO": "bar"},
          "hooks": {
            "PreToolUse": [{"matcher": {"type": "always"}, "hooks": [{"type": "command", "command": "/my/script"}]}]
          }
        }
        """
        try existing.write(to: settings, atomically: true, encoding: .utf8)

        let installer = HookInstaller(settingsPath: settings, hookBinaryPath: "/h/cb-hook")
        try installer.install()

        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: settings)) as! [String: Any]
        let env = json["env"] as! [String: Any]
        XCTAssertEqual(env["FOO"] as? String, "bar")
        XCTAssertEqual(env["CLAUDE_CODE_DISABLE_TERMINAL_TITLE"] as? String, "1")

        let hooks = json["hooks"] as! [String: Any]
        let preToolUse = hooks["PreToolUse"] as! [[String: Any]]
        XCTAssertEqual(preToolUse.count, 2, "should preserve user hook and add ours")
    }

    func testIdempotentReinstall() throws {
        let dir = try makeTempDir()
        let settings = dir.appendingPathComponent("settings.json")
        let installer = HookInstaller(settingsPath: settings, hookBinaryPath: "/h/cb-hook")
        try installer.install()
        try installer.install()
        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: settings)) as! [String: Any]
        let hooks = json["hooks"] as! [String: Any]
        let preToolUse = hooks["PreToolUse"] as! [[String: Any]]
        XCTAssertEqual(preToolUse.count, 1)
    }

    func testMalformedSettingsThrows() throws {
        let dir = try makeTempDir()
        let settings = dir.appendingPathComponent("settings.json")
        // Intentionally invalid JSON
        try "this is not json".write(to: settings, atomically: true, encoding: .utf8)

        let installer = HookInstaller(settingsPath: settings, hookBinaryPath: "/h/cb-hook")
        XCTAssertThrowsError(try installer.install()) { error in
            XCTAssertEqual(error as? HookInstallerError, .malformedSettings)
        }

        // Original content must be untouched after a throw.
        let after = try String(contentsOf: settings, encoding: .utf8)
        XCTAssertEqual(after, "this is not json")
    }

    func testPreservesNonStringEnvValues() throws {
        let dir = try makeTempDir()
        let settings = dir.appendingPathComponent("settings.json")
        let existing = """
        {
          "env": {"PORT": 3000, "DEBUG": true, "NAME": "foo"}
        }
        """
        try existing.write(to: settings, atomically: true, encoding: .utf8)

        let installer = HookInstaller(settingsPath: settings, hookBinaryPath: "/h/cb-hook")
        try installer.install()

        let json = try JSONSerialization.jsonObject(with: Data(contentsOf: settings)) as! [String: Any]
        let env = json["env"] as! [String: Any]
        XCTAssertEqual(env["PORT"] as? Int, 3000)
        XCTAssertEqual(env["DEBUG"] as? Bool, true)
        XCTAssertEqual(env["NAME"] as? String, "foo")
        XCTAssertEqual(env["CLAUDE_CODE_DISABLE_TERMINAL_TITLE"] as? String, "1")
    }

    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}
