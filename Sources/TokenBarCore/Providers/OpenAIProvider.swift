import Foundation

public struct OpenAIProvider: QuotaProvider {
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
            status: .unsupportedMetric("OpenAI adapter needs official endpoint verification")
        )
    }
}
