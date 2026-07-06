import Foundation

public struct AnthropicProvider: QuotaProvider {
    public let providerID: String

    private let config: ProviderConfig
    private let credentialStore: CredentialStore
    private let httpClient: HTTPClient
    private let endpoint = URL(string: "https://api.anthropic.com/v1/organizations/usage_report/messages")!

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

        let formatter = ISO8601DateFormatter()
        let endingAt = now
        let startingAt = Calendar(identifier: .gregorian).date(byAdding: .day, value: -30, to: endingAt) ?? endingAt
        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "starting_at", value: formatter.string(from: startingAt)),
            URLQueryItem(name: "ending_at", value: formatter.string(from: endingAt)),
            URLQueryItem(name: "bucket_width", value: "1d")
        ]

        do {
            let response = try await httpClient.send(
                HTTPRequest(
                    url: components.url!,
                    headers: [
                        "x-api-key": secret,
                        "anthropic-version": "2023-06-01"
                    ]
                )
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

            let decoded = try JSONDecoder().decode(AnthropicUsageResponse.self, from: response.data)
            let input = decoded.data.flatMap(\.results).map(\.inputTokens).reduce(0, +)
            let output = decoded.data.flatMap(\.results).map(\.outputTokens).reduce(0, +)
            return ProviderQuotaSnapshot(
                providerID: config.id,
                displayName: config.name,
                primaryMetric: QuotaMetric(label: "Tokens Used", value: .number(Double(input + output)), unit: .tokens),
                secondaryMetrics: [
                    QuotaMetric(label: "Input", value: .number(Double(input)), unit: .tokens),
                    QuotaMetric(label: "Output", value: .number(Double(output)), unit: .tokens)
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

private struct AnthropicUsageResponse: Decodable {
    let data: [Bucket]

    struct Bucket: Decodable {
        let results: [Result]
    }

    struct Result: Decodable {
        let inputTokens: Int
        let outputTokens: Int

        enum CodingKeys: String, CodingKey {
            case inputTokens = "input_tokens"
            case outputTokens = "output_tokens"
        }
    }
}
