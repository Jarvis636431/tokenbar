import XCTest
@testable import TokenBarCore

final class ConfigStoreTests: XCTestCase {
    func testParsesProviderConfig() throws {
        let yaml = """
        display:
          menuBarProvider: aggregate
          refreshIntervalSeconds: 300

        providers:
          - id: openai-main
            type: openai
            name: OpenAI Main
            credentialRef: openai-main
            enabled: true
        """

        let config = try ConfigStore.parse(yaml: yaml).get()

        XCTAssertEqual(config.display.menuBarProvider, "aggregate")
        XCTAssertEqual(config.display.refreshIntervalSeconds, 300)
        XCTAssertEqual(config.providers.count, 1)
        XCTAssertEqual(config.providers[0].id, "openai-main")
        XCTAssertEqual(config.providers[0].type, .openai)
    }

    func testRejectsGenericHTTPWithoutHTTPS() throws {
        let config = TokenBarConfig(
            display: DisplayConfig(),
            providers: [
                ProviderConfig(
                    id: "local",
                    type: .genericHTTP,
                    name: "Local",
                    credentialRef: "local",
                    enabled: true,
                    endpoint: URL(string: "http://example.com/quota"),
                    valuePath: "remaining",
                    unit: .tokens
                )
            ]
        )

        let errors = ConfigValidator.validate(config)
        XCTAssertEqual(errors, [.nonHTTPSEndpoint(providerID: "local")])
    }

    func testRejectsDuplicateProviderIDs() {
        let config = TokenBarConfig(
            display: DisplayConfig(),
            providers: [
                ProviderConfig(id: "same", type: .openai, name: "A", credentialRef: "a", enabled: true),
                ProviderConfig(id: "same", type: .anthropic, name: "B", credentialRef: "b", enabled: true)
            ]
        )

        let errors = ConfigValidator.validate(config)
        XCTAssertEqual(errors, [.duplicateProviderID("same")])
    }

    func testRendersConfigThatCanBeParsedAgain() throws {
        let config = TokenBarConfig(
            display: DisplayConfig(menuBarProvider: "openrouter-main", refreshIntervalSeconds: 120),
            providers: [
                ProviderConfig(
                    id: "openrouter-main",
                    type: .openrouter,
                    name: "OpenRouter",
                    credentialRef: "openrouter-main",
                    enabled: true
                ),
                ProviderConfig(
                    id: "internal",
                    type: .genericHTTP,
                    name: "Internal",
                    credentialRef: "internal",
                    enabled: false,
                    endpoint: URL(string: "https://example.com/quota")!,
                    valuePath: "data.remaining_tokens",
                    unit: .tokens
                )
            ]
        )

        let yaml = ConfigStore.render(config)
        let parsed = try ConfigStore.parse(yaml: yaml).get()

        XCTAssertEqual(parsed, config)
    }
}
