import Foundation

public struct OpenAIProvider: QuotaProvider {
    public let providerID: String

    private let config: ProviderConfig
    private let credentialStore: CredentialStore
    private let httpClient: HTTPClient
    private let endpoint = URL(string: "https://api.openai.com/v1/organization/costs")!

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

        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
        let end = Int(now.timeIntervalSince1970)
        let start = end - 30 * 24 * 60 * 60
        components.queryItems = [
            URLQueryItem(name: "start_time", value: String(start)),
            URLQueryItem(name: "end_time", value: String(end)),
            URLQueryItem(name: "bucket_width", value: "1d")
        ]

        do {
            let response = try await httpClient.send(
                HTTPRequest(url: components.url!, headers: ["Authorization": "Bearer \(secret)"])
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

            let decoded = try JSONDecoder().decode(OpenAICostsResponse.self, from: response.data)
            let total = decoded.data.flatMap(\.results).compactMap(\.amount?.value).reduce(0, +)
            return ProviderQuotaSnapshot(
                providerID: config.id,
                displayName: config.name,
                primaryMetric: QuotaMetric(label: "Spend", value: .number(total), unit: .usd),
                secondaryMetrics: [
                    QuotaMetric(label: "Window", value: .text("Last 30 days"), unit: .custom(""))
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

private struct OpenAICostsResponse: Decodable {
    let data: [Bucket]

    struct Bucket: Decodable {
        let results: [Result]
    }

    struct Result: Decodable {
        let amount: Amount?
    }

    struct Amount: Decodable {
        let currency: String?
        let value: Double
    }
}
