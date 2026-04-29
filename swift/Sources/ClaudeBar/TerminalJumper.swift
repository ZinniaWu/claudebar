import AppKit
import ApplicationServices

final class TerminalJumper {
    private let terminalBundleIds: [String] = [
        "com.apple.Terminal",
        "com.googlecode.iterm2",
        "com.mitchellh.ghostty",
        "dev.warp.Warp-Stable",
        "net.kovidgoyal.kitty"
    ]

    func jump(toTTY tty: String?) {
        guard let tty, !tty.isEmpty else { return }
        for app in NSWorkspace.shared.runningApplications {
            guard let bid = app.bundleIdentifier, terminalBundleIds.contains(bid) else { continue }
            if processMatches(pid: app.processIdentifier, tty: tty) {
                app.activate()
                Logger.shared.log("jump", "activated \(bid) for tty=\(tty)")
                return
            }
        }
        Logger.shared.log("jump", "no matching terminal for tty=\(tty)", level: "warn")
    }

    private func processMatches(pid: Int32, tty: String) -> Bool {
        let ttyTail = (tty as NSString).lastPathComponent
        let output = run("/bin/ps", args: ["-t", ttyTail, "-o", "ppid="])
        return output.split(separator: "\n").contains { line in
            Int32(line.trimmingCharacters(in: .whitespaces)) == pid
        }
    }

    private func run(_ path: String, args: [String]) -> String {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: path)
        task.arguments = args
        let pipe = Pipe()
        task.standardOutput = pipe
        task.standardError = Pipe()
        try? task.run()
        task.waitUntilExit()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        return String(data: data, encoding: .utf8) ?? ""
    }
}
