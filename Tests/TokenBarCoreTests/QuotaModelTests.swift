import XCTest
@testable import TokenBarCore

final class QuotaModelTests: XCTestCase {
    func testFormatsTokenMetricCompactly() {
        let metric = QuotaMetric(label: "Remaining", value: .number(1_250_000), unit: .tokens)
        XCTAssertEqual(metric.formattedValue, "1.25M tokens")
    }

    func testFormatsCurrencyMetric() {
        let metric = QuotaMetric(label: "Balance", value: .number(12.3), unit: .usd)
        XCTAssertEqual(metric.formattedValue, "$12.30")
    }

    func testSnapshotFreshness() {
        let snapshot = ProviderQuotaSnapshot(
            providerID: "openai-main",
            displayName: "OpenAI Main",
            primaryMetric: QuotaMetric(label: "Used", value: .number(42), unit: .percent),
            secondaryMetrics: [],
            resetDate: nil,
            fetchedAt: Date(timeIntervalSince1970: 100),
            status: .ok
        )

        XCTAssertTrue(snapshot.isFresh(now: Date(timeIntervalSince1970: 200), maxAge: 300))
        XCTAssertFalse(snapshot.isFresh(now: Date(timeIntervalSince1970: 500), maxAge: 300))
    }
}
