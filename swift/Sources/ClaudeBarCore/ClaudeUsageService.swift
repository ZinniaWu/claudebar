import Foundation

public struct ClaudeUsage: Sendable, Equatable {
    public let usedTokens: Int
    public let totalTokens: Int

    public init(usedTokens: Int, totalTokens: Int) {
        self.usedTokens = usedTokens
        self.totalTokens = totalTokens
    }

    public var percent: Int {
        guard totalTokens > 0 else { return 0 }
        return Int((Double(usedTokens) / Double(totalTokens)) * 100)
    }
}

public protocol ClaudeUsageTransport: Sendable {
    func get(_ url: URL, bearer: String) async throws -> (Int, Data)
}

public struct URLSessionTransport: ClaudeUsageTransport {
    public init() {}
    public func get(_ url: URL, bearer: String) async throws -> (Int, Data) {
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")
        let (data, response) = try await URLSession.shared.data(for: req)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        return (status, data)
    }
}

public final class ClaudeUsageService: @unchecked Sendable {
    public static let endpoint = URL(string: "https://api.anthropic.com/api/oauth/usage")!

    private let credentialsPath: URL
    private let transport: ClaudeUsageTransport

    public init(credentialsPath: URL = Paths.claudeCredentials,
                transport: ClaudeUsageTransport = URLSessionTransport()) {
        self.credentialsPath = credentialsPath
        self.transport = transport
    }

    public func fetch() async throws -> ClaudeUsage? {
        guard let token = readAccessToken() else { return nil }
        let (status, data) = try await transport.get(Self.endpoint, bearer: token)
        guard status == 200 else { return nil }
        guard
            let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let used = parsed["used_tokens"] as? Int,
            let total = parsed["total_tokens"] as? Int
        else { return nil }
        return ClaudeUsage(usedTokens: used, totalTokens: total)
    }

    private func readAccessToken() -> String? {
        guard
            let data = try? Data(contentsOf: credentialsPath),
            let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let oauth = obj["claudeAiOauth"] as? [String: Any],
            let token = oauth["accessToken"] as? String
        else { return nil }
        return token
    }
}
