import AppKit
import SwiftUI
import TokenBarCore

struct ProviderListView: View {
    @ObservedObject var model: AppModel
    private let copy = AppCopy.current.menu

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            if let configError = model.configError {
                statusBlock(title: copy.configErrorTitle, detail: configError, isError: true)
            } else if let configNotice = model.configNotice, model.snapshots.isEmpty {
                statusBlock(title: copy.emptyTitle, detail: configNotice, isError: false)
            } else if model.snapshots.isEmpty {
                statusBlock(title: copy.emptyTitle, detail: copy.emptyDetail, isError: false)
            } else {
                providerSnapshots(model.snapshots)
            }

            Divider()

            HStack {
                Button(model.isRefreshing ? copy.refreshing : copy.refresh) {
                    Task { await model.refreshNow() }
                }
                .disabled(model.isRefreshing)

                Button(copy.reloadConfig) {
                    Task { await model.reloadConfig() }
                }

                Button(copy.settings) {
                    SettingsWindowController.shared.show(model: model)
                }

                Spacer()

                Button(copy.quit) {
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
        case .ok: return String(format: copy.okStatus, updated)
        case .missingCredential: return copy.missingCredential
        case .authFailed: return copy.authFailed
        case .rateLimited: return copy.rateLimited
        case .networkUnavailable: return copy.networkUnavailable
        case .providerUnavailable: return copy.providerUnavailable
        case let .invalidConfig(message): return String(format: copy.invalidConfig, message)
        case let .unsupportedMetric(message): return String(format: copy.unsupportedMetric, message)
        case let .unknown(message): return String(format: copy.unknown, message)
        }
    }
}
