import Foundation

public struct HookEvent: Codable, Sendable {
    public let hookType: String
    public let sessionId: String
    public let cliSource: String
    public let toolName: String?
    public let toolUseId: String?
    public let toolInput: JSONValue?
    public let tty: String?
    public let env: [String: String]?
    public let hookVersion: String?
    public let permissionPrompt: String?

    enum CodingKeys: String, CodingKey {
        case hookType = "hook_type"
        case sessionId = "session_id"
        case cliSource = "cli_source"
        case toolName = "tool_name"
        case toolUseId = "tool_use_id"
        case toolInput = "tool_input"
        case tty = "_tty"
        case env = "_env"
        case hookVersion = "_hook_version"
        case permissionPrompt = "permission_prompt"
    }
}

public enum JSONValue: Codable, Sendable {
    case string(String)
    case int(Int)
    case double(Double)
    case bool(Bool)
    case array([JSONValue])
    case object([String: JSONValue])
    case null

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let v = try? c.decode(Bool.self) { self = .bool(v) }
        else if let v = try? c.decode(Int.self) { self = .int(v) }
        else if let v = try? c.decode(Double.self) { self = .double(v) }
        else if let v = try? c.decode(String.self) { self = .string(v) }
        else if let v = try? c.decode([JSONValue].self) { self = .array(v) }
        else if let v = try? c.decode([String: JSONValue].self) { self = .object(v) }
        else { throw DecodingError.typeMismatch(JSONValue.self, .init(codingPath: decoder.codingPath, debugDescription: "unknown")) }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let v): try c.encode(v)
        case .int(let v): try c.encode(v)
        case .double(let v): try c.encode(v)
        case .string(let v): try c.encode(v)
        case .array(let v): try c.encode(v)
        case .object(let v): try c.encode(v)
        }
    }
}
