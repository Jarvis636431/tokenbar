import Foundation
import TokenBarCore

@MainActor
final class AppModel: ObservableObject {
    @Published var menuBarTitle: String = "TokenBar"
    @Published var snapshots: [ProviderQuotaSnapshot] = []
    @Published var configError: String?
    @Published var configNotice: String?
    @Published var config: TokenBarConfig = ConfigStore.exampleConfig()
    @Published var isRefreshing = false

    private let store: QuotaStore
    private let configStore: ConfigStore
    private let configURL: URL
    private var scheduler: RefreshScheduler?
    private var refreshInterval: TimeInterval = 300
    private var menuBarProvider = "aggregate"
    private var hasStarted = false

    init(
        store: QuotaStore = QuotaStore(),
        configStore: ConfigStore = ConfigStore(),
        configURL: URL = ConfigStore.defaultConfigURL
    ) {
        self.store = store
        self.configStore = configStore
        self.configURL = configURL
    }

    func start() {
        guard !hasStarted else { return }
        hasStarted = true

        Task { await reloadConfig() }
    }

    func reloadConfig() async {
        scheduler?.stop()
        scheduler = nil
        await store.clear()
        snapshots = []
        menuBarTitle = "TokenBar"

        switch loadConfigCreatingExampleIfNeeded() {
        case let .failure(error):
            configError = error.description
            config = ConfigStore.exampleConfig()
        case let .success(config):
            self.config = config
            configError = nil
            refreshInterval = config.display.refreshIntervalSeconds
            menuBarProvider = config.display.menuBarProvider
            let registry = ProviderRegistry(
                credentialStore: KeychainCredentialStore(),
                httpClient: URLSessionHTTPClient()
            )
            let providers = config.enabledProviders.compactMap { providerConfig in
                try? registry.makeProvider(for: providerConfig)
            }

            scheduler = RefreshScheduler(providers: providers, store: store)
            scheduler?.start(interval: refreshInterval)
            await refreshNow()
        }
    }

    private func loadConfigCreatingExampleIfNeeded() -> Result<TokenBarConfig, ConfigError> {
        switch configStore.load(from: configURL) {
        case let .success(config):
            configNotice = nil
            return .success(config)
        case .failure(.fileNotFound):
            let example = ConfigStore.exampleConfig()
            switch configStore.save(example, to: configURL) {
            case .success:
                configNotice = AppCopy.current.settings.exampleCreatedMessage
                return .success(example)
            case let .failure(error):
                return .failure(error)
            }
        case let .failure(error):
            return .failure(error)
        }
    }

    func saveConfig(_ config: TokenBarConfig) async -> Result<Void, ConfigError> {
        let result = configStore.save(config, to: configURL)
        if case .success = result {
            await reloadConfig()
        }
        return result
    }

    func createExampleConfig() async -> Result<Void, ConfigError> {
        await saveConfig(ConfigStore.exampleConfig())
    }

    func refreshNow() async {
        isRefreshing = true
        defer { isRefreshing = false }

        await scheduler?.refreshOnce()
        snapshots = await store.snapshots()
        menuBarTitle = await store.menuBarTitle(
            now: Date(),
            maxAge: refreshInterval * 2,
            menuBarProvider: menuBarProvider
        )
    }
}
