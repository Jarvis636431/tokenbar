import Foundation

public protocol QuotaProvider: Sendable {
    var providerID: String { get }
    func fetchQuota(now: Date) async -> ProviderQuotaSnapshot
}

enum ProviderSnapshotFactory {
    static func failure(
        config: ProviderConfig,
        now: Date,
        status: ProviderStatus
    ) -> ProviderQuotaSnapshot {
        ProviderQuotaSnapshot(
            providerID: config.id,
            displayName: config.name,
            primaryMetric: QuotaMetric(label: "Status", value: .text("Unavailable"), unit: .custom("")),
            secondaryMetrics: [],
            resetDate: nil,
            fetchedAt: now,
            status: status
        )
    }
}
