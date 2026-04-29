import XCTest
@testable import ClaudeBarCore

final class ClaudeUsageServiceTests: XCTestCase {
    func testFetchWithMockTransport() async throws {
        let service = ClaudeUsageService(
            credentialsPath: try makeCreds(token: "tok_abc"),
            transport: MockTransport(statusCode: 200, body: """
            {"used_tokens": 47, "total_tokens": 100}
            """.data(using: .utf8)!)
        )
        let usage = try await service.fetch()
        XCTAssertEqual(usage?.usedTokens, 47)
        XCTAssertEqual(usage?.totalTokens, 100)
        XCTAssertEqual(usage?.percent, 47)
    }

    func testNoCredentialsReturnsNil() async throws {
        let service = ClaudeUsageService(
            credentialsPath: URL(fileURLWithPath: "/nonexistent"),
            transport: MockTransport(statusCode: 200, body: Data())
        )
        let usage = try await service.fetch()
        XCTAssertNil(usage)
    }

    func test403ReturnsNil() async throws {
        let service = ClaudeUsageService(
            credentialsPath: try makeCreds(token: "bad"),
            transport: MockTransport(statusCode: 403, body: Data())
        )
        let usage = try await service.fetch()
        XCTAssertNil(usage)
    }

    func testMalformedBodyReturnsNil() async throws {
        let service = ClaudeUsageService(
            credentialsPath: try makeCreds(token: "tok"),
            transport: MockTransport(statusCode: 200, body: Data("not json".utf8))
        )
        let usage = try await service.fetch()
        XCTAssertNil(usage)
    }

    func testPercentRoundsDown() {
        let usage = ClaudeUsage(usedTokens: 333, totalTokens: 1000)
        XCTAssertEqual(usage.percent, 33)
    }

    private func makeCreds(token: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let path = dir.appendingPathComponent("creds.json")
        let body = ["claudeAiOauth": ["accessToken": token]] as [String: Any]
        let data = try JSONSerialization.data(withJSONObject: body)
        try data.write(to: path)
        return path
    }
}

private struct MockTransport: ClaudeUsageTransport {
    let statusCode: Int
    let body: Data
    func get(_ url: URL, bearer: String) async throws -> (Int, Data) {
        (statusCode, body)
    }
}
