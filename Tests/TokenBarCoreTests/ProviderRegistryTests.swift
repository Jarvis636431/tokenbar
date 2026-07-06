import XCTest
@testable import TokenBarCore

final class ProviderRegistryTests: XCTestCase {
    func testCreatesGenericHTTPProvider() throws {
        let registry = ProviderRegistry(
            credentialStore: InMemoryCredentialStore(values: ["internal": "secret"]),
            httpClient: FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 200, data: Data())))
        )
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

        let provider = try registry.makeProvider(for: config)

        XCTAssertTrue(provider is GenericHTTPProvider)
    }
}
