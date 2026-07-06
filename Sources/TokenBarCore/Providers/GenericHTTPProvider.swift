import Foundation

public struct GenericHTTPProvider: QuotaProvider {
    public let providerID: String

    private let config: ProviderConfig
    private let credentialStore: CredentialStore
    private let httpClient: HTTPClient

    public init(config: ProviderConfig, credentialStore: CredentialStore, httpClient: HTTPClient) {
        self.providerID = config.id
        self.config = config
        self.credentialStore = credentialStore
        self.httpClient = httpClient
    }

    public func fetchQuota(now: Date) async -> ProviderQuotaSnapshot {
        guard let endpoint = config.endpoint, endpoint.scheme == "https" else {
            return failure(now: now, status: .invalidConfig("generic-http requires an HTTPS endpoint"))
        }
        guard let valuePath = config.valuePath, let unit = config.unit else {
            return failure(now: now, status: .invalidConfig("generic-http requires valuePath and unit"))
        }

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

            let object = try JSONSerialization.jsonObject(with: response.data)
            guard let value = Self.value(at: valuePath, in: object) else {
                return failure(now: now, status: .unsupportedMetric("Missing value at \(valuePath)"))
            }

            let metricValue: QuotaMetric.Value
            if let number = value as? NSNumber {
                metricValue = .number(number.doubleValue)
            } else if let text = value as? String {
                metricValue = .text(text)
            } else {
                return failure(now: now, status: .unsupportedMetric("Value at \(valuePath) is not a number or string"))
            }

            return ProviderQuotaSnapshot(
                providerID: config.id,
                displayName: config.name,
                primaryMetric: QuotaMetric(label: "Remaining", value: metricValue, unit: unit),
                secondaryMetrics: [],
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

    private static func value(at path: String, in object: Any) -> Any? {
        path.split(separator: ".").reduce(object as Any?) { current, part in
            guard let dictionary = current as? [String: Any] else { return nil }
            return dictionary[String(part)]
        }
    }
}
