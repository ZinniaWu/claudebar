import Foundation
import ClaudeBarCore

final class Logger {
    static let shared = Logger()
    private let queue = DispatchQueue(label: "claudebar.logger")
    private let iso = ISO8601DateFormatter()
    private let fileURL: URL
    private var handle: FileHandle?

    private init() {
        let dir = Paths.logDir
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("app.log")
        if !FileManager.default.fileExists(atPath: fileURL.path) {
            FileManager.default.createFile(atPath: fileURL.path, contents: nil)
        }
        handle = try? FileHandle(forWritingTo: fileURL)
        _ = try? handle?.seekToEnd()
    }

    func log(_ category: String, _ message: String, level: String = "info") {
        let timestamp = iso.string(from: Date())
        let entry: [String: String] = [
            "t": timestamp, "l": level, "c": category, "m": message
        ]
        guard
            let data = try? JSONSerialization.data(withJSONObject: entry),
            var line = String(data: data, encoding: .utf8)
        else { return }
        line += "\n"
        queue.async { [weak self] in
            self?.handle?.write(Data(line.utf8))
        }
    }
}
