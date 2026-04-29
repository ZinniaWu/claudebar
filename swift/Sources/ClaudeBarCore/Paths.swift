import Foundation

public enum Paths {
    public static var home: URL {
        FileManager.default.homeDirectoryForCurrentUser
    }
    public static var claudeBarRoot: URL {
        home.appendingPathComponent(".claudebar")
    }
    public static var runDir: URL {
        claudeBarRoot.appendingPathComponent("run")
    }
    public static var socketPath: URL {
        runDir.appendingPathComponent("app.sock")
    }
    public static var binDir: URL {
        claudeBarRoot.appendingPathComponent("bin")
    }
    public static var hookBinary: URL {
        binDir.appendingPathComponent("cb-hook")
    }
    public static var claudeSettings: URL {
        home.appendingPathComponent(".claude/settings.json")
    }
    public static var claudeCredentials: URL {
        home.appendingPathComponent(".claude/.credentials.json")
    }
    public static var logDir: URL {
        home.appendingPathComponent("Library/Logs/ClaudeBar")
    }
}
