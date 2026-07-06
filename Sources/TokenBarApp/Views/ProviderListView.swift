import AppKit
import SwiftUI
import TokenBarCore

struct ProviderListView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            if let configError = model.configError {
                statusBlock(title: "Config error", detail: configError, isError: true)
            } else if model.snapshots.isEmpty {
                statusBlock(title: "No quota data loaded", detail: "Check the config file and credentials.", isError: false)
            } else {
                providerSnapshots(model.snapshots)
            }

            Divider()

            HStack {
                Button(model.isRefreshing ? "Refreshing..." : "Refresh") {
                    Task { await model.refreshNow() }
                }
                .disabled(model.isRefreshing)

                Button("Settings") {
                    NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                }

                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
            }
        }
        .padding(16)
        .frame(width: 340)
    }

    private var header: some View {
        HStack {
            Text("TokenBar")
                .font(.headline)
            Spacer()
            Text(model.menuBarTitle)
                .font(.body.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }

    private func providerSnapshots(_ snapshots: [ProviderQuotaSnapshot]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(snapshots.enumerated()), id: \.element.providerID) { index, snapshot in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(snapshot.displayName)
                            .font(.headline)
                        Spacer()
                        Text(snapshot.primaryMetric.formattedValue)
                            .font(.body.monospacedDigit())
                    }

                    ForEach(snapshot.secondaryMetrics, id: \.label) { metric in
                        HStack {
                            Text(metric.label)
                            Spacer()
                            Text(metric.formattedValue)
                                .monospacedDigit()
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }

                    Text(statusText(snapshot.status, fetchedAt: snapshot.fetchedAt))
                        .font(.caption)
                        .foregroundStyle(snapshot.status == .ok ? Color.secondary : Color.red)
                }

                if index < snapshots.count - 1 {
                    Divider()
                }
            }
        }
    }

    private func statusBlock(title: String, detail: String, isError: Bool) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.headline)
            Text(detail)
                .font(.caption)
                .foregroundStyle(isError ? .red : .secondary)
        }
    }

    private func statusText(_ status: ProviderStatus, fetchedAt: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        let updated = formatter.localizedString(for: fetchedAt, relativeTo: Date())

        switch status {
        case .ok: return "OK, updated \(updated)"
        case .missingCredential: return "Missing credential"
        case .authFailed: return "Authentication failed"
        case .rateLimited: return "Rate limited"
        case .networkUnavailable: return "Network unavailable"
        case .providerUnavailable: return "Provider unavailable"
        case let .invalidConfig(message): return "Invalid config: \(message)"
        case let .unsupportedMetric(message): return "Unsupported metric: \(message)"
        case let .unknown(message): return "Unknown: \(message)"
        }
    }
}
