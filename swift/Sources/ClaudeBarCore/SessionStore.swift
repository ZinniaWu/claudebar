import Foundation

public struct SessionInfo: Equatable, Sendable {
    public let id: String
    public let source: String
    public var lastActivity: Date
    public var tty: String?
}

public final class SessionStore: @unchecked Sendable {
    private let lock = NSLock()
    private var sessions: [String: SessionInfo] = [:]
    public var onChange: (() -> Void)?

    public init() {}

    public var activeSessions: [SessionInfo] {
        lock.lock()
        defer { lock.unlock() }
        return Array(sessions.values).sorted { $0.lastActivity > $1.lastActivity }
    }

    public func handle(event: HookEvent) {
        lock.lock()
        switch event.hookType {
        case "SessionStart":
            sessions[event.sessionId] = SessionInfo(
                id: event.sessionId,
                source: event.cliSource,
                lastActivity: Date(),
                tty: event.tty
            )
        case "SessionEnd":
            sessions.removeValue(forKey: event.sessionId)
        default:
            if var info = sessions[event.sessionId] {
                info.lastActivity = Date()
                if info.tty == nil, let tty = event.tty { info.tty = tty }
                sessions[event.sessionId] = info
            }
        }
        lock.unlock()
        onChange?()
    }
}
