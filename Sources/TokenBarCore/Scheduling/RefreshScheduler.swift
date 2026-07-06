import Foundation

public final class RefreshScheduler: @unchecked Sendable {
    private let providers: [QuotaProvider]
    private let store: QuotaStore
    private var task: Task<Void, Never>?

    public init(providers: [QuotaProvider], store: QuotaStore) {
        self.providers = providers
        self.store = store
    }

    deinit {
        task?.cancel()
    }

    public func refreshOnce(now: Date = Date()) async {
        await withTaskGroup(of: ProviderQuotaSnapshot.self) { group in
            for provider in providers {
                group.addTask {
                    await provider.fetchQuota(now: now)
                }
            }

            for await snapshot in group {
                await store.update(snapshot)
            }
        }
    }

    public func start(interval: TimeInterval) {
        task?.cancel()
        task = Task {
            while !Task.isCancelled {
                await refreshOnce()
                let nanoseconds = UInt64(interval * 1_000_000_000)
                try? await Task.sleep(nanoseconds: nanoseconds)
            }
        }
    }

    public func stop() {
        task?.cancel()
        task = nil
    }
}
