import Foundation

public enum ProviderRegistryError: Error, Equatable, Sendable {
    case unsupportedProvider(ProviderType)
}

public struct ProviderRegistry: Sendable {
    private let credentialStore: CredentialStore
    private let httpClient: HTTPClient

    public init(credentialStore: CredentialStore, httpClient: HTTPClient) {
        self.credentialStore = credentialStore
        self.httpClient = httpClient
    }

    public func makeProvider(for config: ProviderConfig) throws -> QuotaProvider {
        switch config.type {
        case .genericHTTP:
            return GenericHTTPProvider(config: config, credentialStore: credentialStore, httpClient: httpClient)
        case .openai:
            return OpenAIProvider(config: config, credentialStore: credentialStore, httpClient: httpClient)
        case .anthropic:
            return AnthropicProvider(config: config, credentialStore: credentialStore, httpClient: httpClient)
        case .openrouter:
            return OpenRouterProvider(config: config, credentialStore: credentialStore, httpClient: httpClient)
        }
    }
}
