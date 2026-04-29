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
    private var _onChange: (() -> Void)?

    public init() {}

    public var onChange: (() -> Void)? {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _onChange
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            _onChange = newValue
        }
    }

    public var activeSessions: [SessionInfo] {
        lock.lock()
        defer { lock.unlock() }
        return Array(sessions.values).sorted { $0.lastActivity > $1.lastActivity }
    }

    public func handle(event: HookEvent) {
        let callback: (() -> Void)?
        lock.lock()
        switch event.hookType {
        case "SessionStart":
            // Preserve tty from prior SessionStart if this one is missing it —
            // tty is a stable runtime property, not expected to change mid-session.
            let existingTty = sessions[event.sessionId]?.tty
            sessions[event.sessionId] = SessionInfo(
                id: event.sessionId,
                source: event.cliSource,
                lastActivity: Date(),
                tty: event.tty ?? existingTty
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
        callback = _onChange
        lock.unlock()
        callback?()
    }
}
