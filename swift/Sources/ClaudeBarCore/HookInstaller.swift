import Foundation

public final class HookInstaller {
    public static let supportedEvents: [String] = [
        "Notification", "PermissionRequest", "PermissionDenied",
        "PreToolUse", "PostToolUse", "PostToolUseFailure",
        "PreCompact", "PostCompact",
        "SessionStart", "SessionEnd",
        "Stop", "StopFailure",
        "SubagentStart", "SubagentStop",
        "UserPromptSubmit"
    ]
    private static let markerKey = "__claudebar_managed"

    private let settingsPath: URL
    private let hookBinaryPath: String

    public init(settingsPath: URL, hookBinaryPath: String) {
        self.settingsPath = settingsPath
        self.hookBinaryPath = hookBinaryPath
    }

    public func install() throws {
        try FileManager.default.createDirectory(
            at: settingsPath.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        var root: [String: Any]
        if let data = try? Data(contentsOf: settingsPath),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            root = obj
        } else {
            root = [:]
        }

        var env = root["env"] as? [String: String] ?? [:]
        env["CLAUDE_CODE_DISABLE_TERMINAL_TITLE"] = "1"
        root["env"] = env

        var hooks = root["hooks"] as? [String: Any] ?? [:]
        let managedHook = makeManagedHook()

        for eventName in Self.supportedEvents {
            var entries = hooks[eventName] as? [[String: Any]] ?? []
            entries.removeAll { ($0[Self.markerKey] as? Bool) == true }
            entries.append(managedHook)
            hooks[eventName] = entries
        }
        root["hooks"] = hooks

        let data = try JSONSerialization.data(
            withJSONObject: root,
            options: [.prettyPrinted, .sortedKeys]
        )
        try data.write(to: settingsPath, options: .atomic)
    }

    private func makeManagedHook() -> [String: Any] {
        let cmd = "/bin/sh -c '[ -x \"\(hookBinaryPath)\" ] && exec \"\(hookBinaryPath)\" --source claude; exit 0'"
        return [
            "matcher": ["type": "always"],
            "hooks": [["type": "command", "command": cmd]],
            Self.markerKey: true
        ]
    }
}
