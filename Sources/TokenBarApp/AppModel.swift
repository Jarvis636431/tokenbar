import Foundation
import TokenBarCore

@MainActor
final class AppModel: ObservableObject {
    @Published var menuBarTitle: String = "TokenBar"
    @Published var snapshots: [ProviderQuotaSnapshot] = []
    @Published var configError: String?
    @Published var isRefreshing = false

    private let store = QuotaStore()
    private var scheduler: RefreshScheduler?
    private var refreshInterval: TimeInterval = 300
    private var hasStarted = false

    func start() {
        guard !hasStarted else { return }
        hasStarted = true

        switch ConfigStore().load() {
        case let .failure(error):
            configError = error.description
        case let .success(config):
            refreshInterval = config.display.refreshIntervalSeconds
            let registry = ProviderRegistry(
                credentialStore: KeychainCredentialStore(),
                httpClient: URLSessionHTTPClient()
            )
            let providers = config.enabledProviders.compactMap { providerConfig in
                try? registry.makeProvider(for: providerConfig)
            }

            scheduler = RefreshScheduler(providers: providers, store: store)
            scheduler?.start(interval: refreshInterval)
            Task { await refreshNow() }
        }
    }

    func refreshNow() async {
        isRefreshing = true
        defer { isRefreshing = false }

        await scheduler?.refreshOnce()
        snapshots = await store.snapshots()
        menuBarTitle = await store.menuBarTitle(now: Date(), maxAge: refreshInterval * 2)
    }
}
