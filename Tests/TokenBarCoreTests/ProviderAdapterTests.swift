import XCTest
@testable import TokenBarCore

final class ProviderAdapterTests: XCTestCase {
    func testOpenAICostsResponse() async {
        let data = #"{"data":[{"results":[{"amount":{"currency":"usd","value":1.25}}]}]}"#.data(using: .utf8)!
        let http = FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 200, data: data)))
        let provider = OpenAIProvider(
            config: ProviderConfig(id: "openai", type: .openai, name: "OpenAI", credentialRef: "openai", enabled: true),
            credentialStore: InMemoryCredentialStore(values: ["openai": "key"]),
            httpClient: http
        )

        let snapshot = await provider.fetchQuota(now: Date(timeIntervalSince1970: 100))

        XCTAssertEqual(snapshot.status, .ok)
        XCTAssertEqual(snapshot.primaryMetric.label, "Spend")
        XCTAssertEqual(snapshot.primaryMetric.formattedValue, "$1.25")
    }

    func testAnthropicUsageResponse() async {
        let data = #"{"data":[{"starting_at":"2026-07-01T00:00:00Z","ending_at":"2026-07-02T00:00:00Z","results":[{"input_tokens":100,"output_tokens":50}]}]}"#.data(using: .utf8)!
        let http = FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 200, data: data)))
        let provider = AnthropicProvider(
            config: ProviderConfig(id: "anthropic", type: .anthropic, name: "Anthropic", credentialRef: "anthropic", enabled: true),
            credentialStore: InMemoryCredentialStore(values: ["anthropic": "key"]),
            httpClient: http
        )

        let snapshot = await provider.fetchQuota(now: Date(timeIntervalSince1970: 100))

        XCTAssertEqual(snapshot.status, .ok)
        XCTAssertEqual(snapshot.primaryMetric.label, "Tokens Used")
        XCTAssertEqual(snapshot.primaryMetric.formattedValue, "150 tokens")
    }

    func testOpenRouterCreditsResponse() async {
        let data = #"{"data":{"total_credits":10.0,"total_usage":2.5}}"#.data(using: .utf8)!
        let http = FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 200, data: data)))
        let provider = OpenRouterProvider(
            config: ProviderConfig(id: "openrouter", type: .openrouter, name: "OpenRouter", credentialRef: "openrouter", enabled: true),
            credentialStore: InMemoryCredentialStore(values: ["openrouter": "key"]),
            httpClient: http
        )

        let snapshot = await provider.fetchQuota(now: Date(timeIntervalSince1970: 100))

        XCTAssertEqual(snapshot.status, .ok)
        XCTAssertEqual(snapshot.primaryMetric.label, "Remaining")
        XCTAssertEqual(snapshot.primaryMetric.formattedValue, "$7.50")
    }

    func testBuiltInProviderMaps401ToAuthFailed() async {
        let http = FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 401, data: Data())))
        let provider = OpenRouterProvider(
            config: ProviderConfig(id: "openrouter", type: .openrouter, name: "OpenRouter", credentialRef: "openrouter", enabled: true),
            credentialStore: InMemoryCredentialStore(values: ["openrouter": "key"]),
            httpClient: http
        )

        let snapshot = await provider.fetchQuota(now: Date())

        XCTAssertEqual(snapshot.status, .authFailed)
    }
}
