import XCTest
@testable import TokenBarCore

final class RefreshSchedulerTests: XCTestCase {
    func testRefreshStoresSnapshots() async {
        let store = QuotaStore()
        let provider = StubQuotaProvider(snapshot: ProviderQuotaSnapshot(
            providerID: "openrouter",
            displayName: "OpenRouter",
            primaryMetric: QuotaMetric(label: "Remaining", value: .number(7.5), unit: .usd),
            secondaryMetrics: [],
            resetDate: nil,
            fetchedAt: Date(timeIntervalSince1970: 100),
            status: .ok
        ))
        let scheduler = RefreshScheduler(providers: [provider], store: store)

        await scheduler.refreshOnce(now: Date(timeIntervalSince1970: 100))

        XCTAssertEqual(await store.snapshot(for: "openrouter")?.primaryMetric.formattedValue, "$7.50")
    }

    func testMenuBarTitleShowsSingleProviderMetric() async {
        let store = QuotaStore()
        await store.update(ProviderQuotaSnapshot(
            providerID: "openrouter",
            displayName: "OpenRouter",
            primaryMetric: QuotaMetric(label: "Remaining", value: .number(7.5), unit: .usd),
            secondaryMetrics: [],
            resetDate: nil,
            fetchedAt: Date(timeIntervalSince1970: 100),
            status: .ok
        ))

        let title = await store.menuBarTitle(now: Date(timeIntervalSince1970: 120), maxAge: 300)

        XCTAssertEqual(title, "$7.50")
    }
}

private struct StubQuotaProvider: QuotaProvider {
    let snapshot: ProviderQuotaSnapshot
    var providerID: String { snapshot.providerID }

    func fetchQuota(now: Date) async -> ProviderQuotaSnapshot {
        snapshot
    }
}
