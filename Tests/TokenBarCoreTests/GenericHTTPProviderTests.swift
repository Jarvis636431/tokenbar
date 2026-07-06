import XCTest
@testable import TokenBarCore

final class GenericHTTPProviderTests: XCTestCase {
    func testFetchesConfiguredJSONValue() async throws {
        let config = ProviderConfig(
            id: "internal",
            type: .genericHTTP,
            name: "Internal",
            credentialRef: "internal",
            enabled: true,
            endpoint: URL(string: "https://example.com/quota")!,
            valuePath: "data.remaining_tokens",
            unit: .tokens
        )
        let http = FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 200, data: #"{"data":{"remaining_tokens":1250000}}"#.data(using: .utf8)!)))
        let provider = GenericHTTPProvider(config: config, credentialStore: InMemoryCredentialStore(values: ["internal": "secret"]), httpClient: http)

        let snapshot = await provider.fetchQuota(now: Date(timeIntervalSince1970: 100))

        XCTAssertEqual(snapshot.status, .ok)
        XCTAssertEqual(snapshot.primaryMetric.formattedValue, "1.25M tokens")
        XCTAssertEqual(http.requests.first?.headers["Authorization"], "Bearer secret")
    }

    func testReturnsAuthFailedFor401() async throws {
        let config = ProviderConfig(
            id: "internal",
            type: .genericHTTP,
            name: "Internal",
            credentialRef: "internal",
            enabled: true,
            endpoint: URL(string: "https://example.com/quota")!,
            valuePath: "remaining",
            unit: .tokens
        )
        let http = FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 401, data: Data())))
        let provider = GenericHTTPProvider(config: config, credentialStore: InMemoryCredentialStore(values: ["internal": "secret"]), httpClient: http)

        let snapshot = await provider.fetchQuota(now: Date())

        XCTAssertEqual(snapshot.status, .authFailed)
    }
}
