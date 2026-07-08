import XCTest
@testable import TokenBarApp
@testable import TokenBarCore

@MainActor
final class AppModelTests: XCTestCase {
    func testReloadConfigClearsCachedSnapshotsBeforeStartingNewScheduler() async {
        let configURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("TokenBarAppTests-\(UUID().uuidString)")
            .appendingPathComponent("config.yaml")
        let config = TokenBarConfig(display: DisplayConfig(), providers: [])
        XCTAssertEqual(ConfigStore().save(config, to: configURL), .success(()))

        let store = QuotaStore()
        await store.update(ProviderQuotaSnapshot(
            providerID: "old-provider",
            displayName: "Old Provider",
            primaryMetric: QuotaMetric(label: "Remaining", value: .number(9), unit: .usd),
            secondaryMetrics: [],
            resetDate: nil,
            fetchedAt: Date(),
            status: .ok
        ))
        let model = AppModel(store: store, configURL: configURL)

        await model.reloadConfig()

        XCTAssertTrue(await store.snapshots().isEmpty)
    }
}
