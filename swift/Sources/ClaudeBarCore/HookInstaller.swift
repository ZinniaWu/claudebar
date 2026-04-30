import Foundation

public enum HookInstallerError: Error {
    case malformedSettings
}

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
    private let settingsPath: URL
    private let hookBinaryPath: String

    public init(settingsPath: URL, hookBinaryPath: String) {
        // Our hook command uses single-quoted shell escaping, so the path
        // must not itself contain a single quote. Paths under ~/.claudebar
        // never do, but guard against future misuse.
        precondition(!hookBinaryPath.contains("'"),
                     "hookBinaryPath must not contain single quotes")
        self.settingsPath = settingsPath
        self.hookBinaryPath = hookBinaryPath
    }

    public func install() throws {
        try FileManager.default.createDirectory(
            at: settingsPath.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        var root: [String: Any] = [:]
        if FileManager.default.fileExists(atPath: settingsPath.path) {
            let data = try Data(contentsOf: settingsPath)
            if !data.isEmpty {
                guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    // Refuse to overwrite a file we can't parse — preserving the user's
                    // settings is more important than installing our hooks.
                    throw HookInstallerError.malformedSettings
                }
                root = obj
            }
        }

        // Preserve arbitrary JSON value types (numbers, booleans, nested objects) the
        // user may have under `env`. We only own CLAUDE_CODE_DISABLE_TERMINAL_TITLE.
        var env = root["env"] as? [String: Any] ?? [:]
        env["CLAUDE_CODE_DISABLE_TERMINAL_TITLE"] = "1"
        root["env"] = env

        var hooks = root["hooks"] as? [String: Any] ?? [:]
        let managedHook = makeManagedHook()

        for eventName in Self.supportedEvents {
            var entries = hooks[eventName] as? [[String: Any]] ?? []
            // Identify our own entries by the embedded hookBinaryPath inside the
            // inner command string. Avoids adding unknown keys that would fail
            // Claude Code's settings.json schema validation.
            entries.removeAll { isManaged($0) }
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
            "matcher": "*",
            "hooks": [["type": "command", "command": cmd]]
        ]
    }

    private func isManaged(_ entry: [String: Any]) -> Bool {
        guard let innerHooks = entry["hooks"] as? [[String: Any]] else { return false }
        return innerHooks.contains { ($0["command"] as? String)?.contains(hookBinaryPath) == true }
    }
}
