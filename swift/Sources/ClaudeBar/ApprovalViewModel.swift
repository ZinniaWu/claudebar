import Combine
import ClaudeBarCore
import Foundation

@MainActor
final class ApprovalViewModel: ObservableObject {
    @Published private(set) var current: PendingRequest?

    private let handler: PermissionHandler

    init(handler: PermissionHandler) {
        self.handler = handler
        handler.onPendingChange = { [weak self] pending in
            Task { @MainActor in
                Logger.shared.log("approval", "pending=\(pending.count) first=\(pending.first?.event.toolName ?? "nil")")
                self?.current = pending.first
            }
        }
    }

    var toolName: String { current?.event.toolName ?? "(unknown tool)" }

    var inputSummary: String {
        guard let input = current?.event.toolInput else { return "" }
        if case .object(let dict) = input {
            if let cmdValue = dict["command"], case .string(let cmd) = cmdValue { return cmd }
            if let pathValue = dict["file_path"], case .string(let path) = pathValue { return path }
        }
        return ""
    }

    func allow() { resolve(.allow) }
    func deny() { resolve(.deny) }
    func always() { resolve(.always) }

    private func resolve(_ decision: PermissionDecision) {
        handler.resolve(id: current?.id, decision: decision)
    }
}
