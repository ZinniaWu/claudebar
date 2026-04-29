import Foundation

public struct PendingRequest: Identifiable, Sendable {
    public let id: UUID
    public let event: HookEvent
    public let createdAt: Date
}

public final class PermissionHandler: @unchecked Sendable {
    public typealias Responder = (PermissionDecision) -> Void

    private let lock = NSLock()
    private var queue: [UUID: (PendingRequest, Responder)] = [:]
    private var _onPendingChange: (([PendingRequest]) -> Void)?
    private let timeout: TimeInterval

    public init(timeout: TimeInterval = 30.0) {
        self.timeout = timeout
    }

    public var onPendingChange: (([PendingRequest]) -> Void)? {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _onPendingChange
        }
        set {
            lock.lock()
            defer { lock.unlock() }
            _onPendingChange = newValue
        }
    }

    public var pendingRequests: [PendingRequest] {
        lock.lock()
        defer { lock.unlock() }
        return queue.values.map { $0.0 }.sorted { $0.createdAt < $1.createdAt }
    }

    public func enqueue(event: HookEvent, responder: @escaping Responder) {
        let id = UUID()
        let request = PendingRequest(id: id, event: event, createdAt: Date())

        lock.lock()
        queue[id] = (request, responder)
        lock.unlock()

        notifyChange()

        DispatchQueue.global().asyncAfter(deadline: .now() + timeout) { [weak self] in
            self?.resolve(id: id, decision: .allow)
        }
    }

    public func resolve(id: UUID?, decision: PermissionDecision) {
        guard let id = id else { return }

        lock.lock()
        let entry = queue.removeValue(forKey: id)
        lock.unlock()

        guard let (_, responder) = entry else { return }
        responder(decision)
        notifyChange()
    }

    private func notifyChange() {
        let snapshot = pendingRequests
        let callback: (([PendingRequest]) -> Void)?
        lock.lock()
        callback = _onPendingChange
        lock.unlock()
        DispatchQueue.main.async {
            callback?(snapshot)
        }
    }
}
