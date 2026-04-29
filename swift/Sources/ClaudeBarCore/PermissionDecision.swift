import Foundation

public enum PermissionDecision: String, Codable, Sendable {
    case allow
    case deny
    case always
}

public struct PermissionResponse: Codable, Sendable {
    public let decision: PermissionDecision
    public init(decision: PermissionDecision) {
        self.decision = decision
    }
}
