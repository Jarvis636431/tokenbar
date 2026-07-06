import Foundation

public actor QuotaStore {
    private var snapshotsByProviderID: [String: ProviderQuotaSnapshot] = [:]

    public init() {}

    public func update(_ snapshot: ProviderQuotaSnapshot) {
        snapshotsByProviderID[snapshot.providerID] = snapshot
    }

    public func clear() {
        snapshotsByProviderID.removeAll()
    }

    public func snapshot(for providerID: String) -> ProviderQuotaSnapshot? {
        snapshotsByProviderID[providerID]
    }

    public func snapshots() -> [ProviderQuotaSnapshot] {
        snapshotsByProviderID.values.sorted { $0.displayName < $1.displayName }
    }

    public func menuBarTitle(now: Date, maxAge: TimeInterval, menuBarProvider: String = "aggregate") -> String {
        let values = Array(snapshotsByProviderID.values)
        guard !values.isEmpty else {
            return "TokenBar"
        }

        if menuBarProvider != "aggregate",
           let snapshot = snapshotsByProviderID[menuBarProvider] {
            guard snapshot.status == .ok, snapshot.isFresh(now: now, maxAge: maxAge) else {
                return snapshot.displayName
            }
            return snapshot.primaryMetric.formattedValue
        }

        if values.count == 1,
           let snapshot = values.first,
           snapshot.status == .ok,
           snapshot.isFresh(now: now, maxAge: maxAge) {
            return snapshot.primaryMetric.formattedValue
        }

        let okCount = values.filter { $0.status == .ok && $0.isFresh(now: now, maxAge: maxAge) }.count
        return "\(okCount)/\(values.count) OK"
    }
}
