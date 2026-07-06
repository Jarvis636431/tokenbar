import Foundation

public struct QuotaMetric: Equatable, Sendable {
    public enum Value: Equatable, Sendable {
        case number(Double)
        case text(String)
    }

    public let label: String
    public let value: Value
    public let unit: QuotaUnit

    public init(label: String, value: Value, unit: QuotaUnit) {
        self.label = label
        self.value = value
        self.unit = unit
    }

    public var formattedValue: String {
        switch (value, unit) {
        case let (.text(text), _):
            return text
        case let (.number(value), .tokens):
            return "\(Self.compact(value)) tokens"
        case let (.number(value), .requests):
            return "\(Self.compact(value)) req"
        case let (.number(value), .credits):
            return "\(Self.compact(value)) credits"
        case let (.number(value), .usd):
            return String(format: "$%.2f", value)
        case let (.number(value), .percent):
            return String(format: "%.0f%%", value)
        case let (.number(value), .custom(unit)):
            if unit.isEmpty {
                return Self.compact(value)
            }
            return "\(Self.compact(value)) \(unit)"
        }
    }

    private static func compact(_ value: Double) -> String {
        let absValue = abs(value)
        if absValue >= 1_000_000 {
            return String(format: "%.2fM", value / 1_000_000)
        }
        if absValue >= 1_000 {
            return String(format: "%.1fK", value / 1_000)
        }
        if value.rounded() == value {
            return String(format: "%.0f", value)
        }
        return String(format: "%.2f", value)
    }
}

public enum QuotaUnit: Equatable, Sendable {
    case tokens
    case requests
    case credits
    case usd
    case percent
    case custom(String)
}

public struct ProviderQuotaSnapshot: Equatable, Sendable {
    public let providerID: String
    public let displayName: String
    public let primaryMetric: QuotaMetric
    public let secondaryMetrics: [QuotaMetric]
    public let resetDate: Date?
    public let fetchedAt: Date
    public let status: ProviderStatus

    public init(
        providerID: String,
        displayName: String,
        primaryMetric: QuotaMetric,
        secondaryMetrics: [QuotaMetric],
        resetDate: Date?,
        fetchedAt: Date,
        status: ProviderStatus
    ) {
        self.providerID = providerID
        self.displayName = displayName
        self.primaryMetric = primaryMetric
        self.secondaryMetrics = secondaryMetrics
        self.resetDate = resetDate
        self.fetchedAt = fetchedAt
        self.status = status
    }

    public func isFresh(now: Date, maxAge: TimeInterval) -> Bool {
        now.timeIntervalSince(fetchedAt) <= maxAge
    }
}

public enum ProviderStatus: Equatable, Sendable {
    case ok
    case missingCredential
    case authFailed
    case rateLimited
    case networkUnavailable
    case providerUnavailable
    case invalidConfig(String)
    case unsupportedMetric(String)
    case unknown(String)
}
