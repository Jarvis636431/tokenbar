import Foundation

public struct AnthropicProvider: QuotaProvider {
    public let providerID: String
    private let config: ProviderConfig

    public init(config: ProviderConfig, credentialStore: CredentialStore, httpClient: HTTPClient) {
        self.providerID = config.id
        self.config = config
    }

    public func fetchQuota(now: Date) async -> ProviderQuotaSnapshot {
        ProviderSnapshotFactory.failure(
            config: config,
            now: now,
            status: .unsupportedMetric("Anthropic adapter needs official endpoint verification")
        )
    }
}
