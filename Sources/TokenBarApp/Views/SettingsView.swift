import SwiftUI
import TokenBarCore

struct SettingsView: View {
    @State private var credentialRef = ""
    @State private var secret = ""
    @State private var message: SettingsMessage?

    private let credentialStore = KeychainCredentialStore()
    private let copy = SettingsCopy.current

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            header

            VStack(alignment: .leading, spacing: 16) {
                settingsSection(
                    systemImage: "doc.text",
                    title: copy.configTitle,
                    subtitle: copy.configSubtitle
                ) {
                    Text(ConfigStore.defaultConfigURL.path)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                Divider()

                settingsSection(
                    systemImage: "key",
                    title: copy.credentialTitle,
                    subtitle: copy.credentialSubtitle
                ) {
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text(copy.credentialRefLabel)
                                .foregroundStyle(.secondary)
                            TextField(copy.credentialRefPlaceholder, text: $credentialRef)
                                .textFieldStyle(.roundedBorder)
                        }

                        GridRow {
                            Text(copy.apiKeyLabel)
                                .foregroundStyle(.secondary)
                            SecureField(copy.apiKeyPlaceholder, text: $secret)
                                .textFieldStyle(.roundedBorder)
                        }
                    }

                    HStack(spacing: 10) {
                        Button(copy.saveButton) {
                            saveCredential()
                        }
                        .keyboardShortcut(.defaultAction)
                        .disabled(credentialRef.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || secret.isEmpty)

                        if let message {
                            Label(message.text, systemImage: message.isError ? "exclamationmark.triangle" : "checkmark.circle")
                                .font(.caption)
                                .foregroundStyle(message.isError ? Color.red : Color.green)
                                .lineLimit(2)
                        }
                    }
                }
            }
            .padding(.leading, 2)

            Spacer(minLength: 0)
        }
        .padding(24)
        .frame(width: 560, height: 380)
    }

    private func saveCredential() {
        let trimmedRef = credentialRef.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try credentialStore.save(secret: secret, for: trimmedRef)
            secret = ""
            message = SettingsMessage(text: copy.savedMessage(trimmedRef), isError: false)
        } catch {
            message = SettingsMessage(text: copy.saveFailedMessage(error), isError: true)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(copy.title)
                .font(.system(size: 24, weight: .semibold))
            Text(copy.subtitle)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private func settingsSection<Content: View>(
        systemImage: String,
        title: String,
        subtitle: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Color.accentColor)
                .frame(width: 24, height: 24)

            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                content()
            }
        }
    }
}

struct SettingsCopy {
    let windowTitle: String
    let title: String
    let subtitle: String
    let configTitle: String
    let configSubtitle: String
    let credentialTitle: String
    let credentialSubtitle: String
    let credentialRefLabel: String
    let credentialRefPlaceholder: String
    let apiKeyLabel: String
    let apiKeyPlaceholder: String
    let saveButton: String
    let savedTemplate: String
    let saveFailedPrefix: String

    static var current: SettingsCopy {
        let language = Locale.preferredLanguages.first?.lowercased() ?? ""
        return language.hasPrefix("zh") ? .chinese : .english
    }

    func savedMessage(_ reference: String) -> String {
        String(format: savedTemplate, reference)
    }

    func saveFailedMessage(_ error: Error) -> String {
        "\(saveFailedPrefix): \(error)"
    }

    private static let english = SettingsCopy(
        windowTitle: "TokenBar Settings",
        title: "TokenBar Settings",
        subtitle: "Manage the local config file and API credentials used by the menu bar.",
        configTitle: "Configuration file",
        configSubtitle: "TokenBar reads provider definitions from this YAML file.",
        credentialTitle: "Keychain credential",
        credentialSubtitle: "Save an API key using the same credentialRef from config.yaml.",
        credentialRefLabel: "Reference",
        credentialRefPlaceholder: "openrouter-main",
        apiKeyLabel: "API key",
        apiKeyPlaceholder: "Paste API key",
        saveButton: "Save to Keychain",
        savedTemplate: "Saved %@ to Keychain.",
        saveFailedPrefix: "Could not save credential"
    )

    private static let chinese = SettingsCopy(
        windowTitle: "TokenBar 设置",
        title: "TokenBar 设置",
        subtitle: "管理菜单栏读取的本地配置文件和 API 凭据。",
        configTitle: "配置文件",
        configSubtitle: "TokenBar 会从这个 YAML 文件读取 provider 定义。",
        credentialTitle: "钥匙串凭据",
        credentialSubtitle: "使用 config.yaml 里的同名 credentialRef 保存 API key。",
        credentialRefLabel: "引用名",
        credentialRefPlaceholder: "openrouter-main",
        apiKeyLabel: "API key",
        apiKeyPlaceholder: "粘贴 API key",
        saveButton: "保存到钥匙串",
        savedTemplate: "已保存 %@ 到钥匙串。",
        saveFailedPrefix: "无法保存凭据"
    )
}

private struct SettingsMessage {
    let text: String
    let isError: Bool
}
