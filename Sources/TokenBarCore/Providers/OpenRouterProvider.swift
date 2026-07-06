import Foundation

public struct OpenRouterProvider: QuotaProvider {
    public let providerID: String

    private let config: ProviderConfig
    private let credentialStore: CredentialStore
    private let httpClient: HTTPClient
    private let endpoint = URL(string: "https://openrouter.ai/api/v1/credits")!

    public init(config: ProviderConfig, credentialStore: CredentialStore, httpClient: HTTPClient) {
        self.providerID = config.id
        self.config = config
        self.credentialStore = credentialStore
        self.httpClient = httpClient
    }

    public func fetchQuota(now: Date) async -> ProviderQuotaSnapshot {
        let secret: String
        do {
            secret = try credentialStore.secret(for: config.credentialRef)
        } catch {
            return failure(now: now, status: .missingCredential)
        }

        do {
            let response = try await httpClient.send(
                HTTPRequest(url: endpoint, headers: ["Authorization": "Bearer \(secret)"])
            )
            switch response.statusCode {
            case 401, 403:
                return failure(now: now, status: .authFailed)
            case 429:
                return failure(now: now, status: .rateLimited)
            case 200..<300:
                break
            default:
                return failure(now: now, status: .providerUnavailable)
            }

            let decoded = try JSONDecoder().decode(OpenRouterCreditsResponse.self, from: response.data)
            let remaining = decoded.data.totalCredits - decoded.data.totalUsage
            return ProviderQuotaSnapshot(
                providerID: config.id,
                displayName: config.name,
                primaryMetric: QuotaMetric(label: "Remaining", value: .number(remaining), unit: .usd),
                secondaryMetrics: [
                    QuotaMetric(label: "Total Credits", value: .number(decoded.data.totalCredits), unit: .usd),
                    QuotaMetric(label: "Total Usage", value: .number(decoded.data.totalUsage), unit: .usd)
                ],
                resetDate: nil,
                fetchedAt: now,
                status: .ok
            )
        } catch {
            return failure(now: now, status: .networkUnavailable)
        }
    }

    private func failure(now: Date, status: ProviderStatus) -> ProviderQuotaSnapshot {
        ProviderSnapshotFactory.failure(config: config, now: now, status: status)
    }
}

private struct OpenRouterCreditsResponse: Decodable {
    let data: DataPayload

    struct DataPayload: Decodable {
        let totalCredits: Double
        let totalUsage: Double

        enum CodingKeys: String, CodingKey {
            case totalCredits = "total_credits"
            case totalUsage = "total_usage"
        }
    }
}
