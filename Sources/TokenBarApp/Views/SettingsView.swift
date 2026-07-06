import SwiftUI
import TokenBarCore

struct SettingsView: View {
    @ObservedObject var model: AppModel

    @State private var draft = SettingsDraft(config: ConfigStore.exampleConfig())
    @State private var selectedProviderID: String?
    @State private var secret = ""
    @State private var message: SettingsMessage?

    private let credentialStore = KeychainCredentialStore()
    private let copy = SettingsCopy.current

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header

            HStack(alignment: .top, spacing: 18) {
                providerList
                    .frame(width: 210)

                Divider()

                VStack(alignment: .leading, spacing: 16) {
                    displaySection
                    Divider()

                    if let selectedProviderBinding {
                        providerEditor(selectedProviderBinding)
                    } else {
                        emptyProviderState
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }

            Divider()
            footer
        }
        .padding(22)
        .frame(width: 760, height: 540)
        .onAppear(perform: loadFromModel)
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

    private var providerList: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(copy.providersTitle, systemImage: "server.rack")
                    .font(.headline)
                Spacer()
                Button {
                    addProvider()
                } label: {
                    Image(systemName: "plus")
                }
                .help(copy.addProvider)
            }

            List(selection: $selectedProviderID) {
                ForEach(draft.providers) { provider in
                    HStack(spacing: 8) {
                        Circle()
                            .fill(provider.enabled ? Color.green : Color.secondary)
                            .frame(width: 8, height: 8)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(provider.name.isEmpty ? provider.id : provider.name)
                                .lineLimit(1)
                            Text(provider.type.rawValue)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tag(provider.id)
                }
            }
            .frame(height: 330)

            Button(role: .destructive) {
                deleteSelectedProvider()
            } label: {
                Label(copy.deleteProvider, systemImage: "trash")
            }
            .disabled(selectedProviderID == nil)
        }
    }

    private var displaySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(copy.menuBarTitle, systemImage: "menubar.rectangle")
                .font(.headline)

            Picker(copy.menuBarPickerLabel, selection: $draft.menuBarProvider) {
                Text(copy.aggregateOption).tag("aggregate")
                ForEach(draft.providers) { provider in
                    Text(provider.name.isEmpty ? provider.id : provider.name).tag(provider.id)
                }
            }
            .pickerStyle(.menu)

            Stepper(
                "\(copy.refreshInterval): \(Int(draft.refreshIntervalSeconds))s",
                value: $draft.refreshIntervalSeconds,
                in: 60...3600,
                step: 60
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    private func providerEditor(_ provider: Binding<ProviderDraft>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(copy.providerDetailsTitle, systemImage: "slider.horizontal.3")
                    .font(.headline)
                Spacer()
                Toggle(copy.enabledLabel, isOn: provider.enabled)
                    .toggleStyle(.switch)
            }

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                GridRow {
                    Text("ID").foregroundStyle(.secondary)
                    TextField("openrouter-main", text: provider.id)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: provider.wrappedValue.id) { newValue in
                            selectedProviderID = newValue
                        }
                }

                GridRow {
                    Text(copy.typeLabel).foregroundStyle(.secondary)
                    Picker(copy.typeLabel, selection: provider.type) {
                        ForEach(ProviderType.allCasesForUI, id: \.rawValue) { type in
                            Text(type.rawValue).tag(type)
                        }
                    }
                    .pickerStyle(.menu)
                }

                GridRow {
                    Text(copy.nameLabel).foregroundStyle(.secondary)
                    TextField("OpenRouter", text: provider.name)
                        .textFieldStyle(.roundedBorder)
                }

                GridRow {
                    Text(copy.credentialRefLabel).foregroundStyle(.secondary)
                    TextField("openrouter-main", text: provider.credentialRef)
                        .textFieldStyle(.roundedBorder)
                }
            }

            if provider.wrappedValue.type == .genericHTTP {
                genericHTTPFields(provider)
            }

            credentialSection(provider.wrappedValue.credentialRef)
        }
    }

    private func genericHTTPFields(_ provider: Binding<ProviderDraft>) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
            GridRow {
                Text("Endpoint").foregroundStyle(.secondary)
                TextField("https://example.com/api/quota", text: provider.endpoint)
                    .textFieldStyle(.roundedBorder)
            }

            GridRow {
                Text("Value path").foregroundStyle(.secondary)
                TextField("data.remaining_tokens", text: provider.valuePath)
                    .textFieldStyle(.roundedBorder)
            }

            GridRow {
                Text("Unit").foregroundStyle(.secondary)
                Picker("Unit", selection: provider.unit) {
                    Text("tokens").tag("tokens")
                    Text("requests").tag("requests")
                    Text("credits").tag("credits")
                    Text("usd").tag("usd")
                    Text("percent").tag("percent")
                }
                .pickerStyle(.segmented)
            }
        }
    }

    private func credentialSection(_ reference: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(copy.credentialTitle)
                .font(.headline)
            HStack {
                SecureField(copy.apiKeyPlaceholder, text: $secret)
                    .textFieldStyle(.roundedBorder)
                Button(copy.saveCredentialButton) {
                    saveCredential(reference: reference)
                }
                .disabled(reference.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || secret.isEmpty)
            }
        }
    }

    private var emptyProviderState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(copy.noProviderSelected)
                .font(.headline)
            Text(copy.noProviderHelp)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private var footer: some View {
        HStack {
            Text(ConfigStore.defaultConfigURL.path)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)

            Spacer()

            if let message {
                Label(message.text, systemImage: message.isError ? "exclamationmark.triangle" : "checkmark.circle")
                    .font(.caption)
                    .foregroundStyle(message.isError ? Color.red : Color.green)
            }

            Button(copy.reloadButton) {
                model.reloadConfig()
                loadFromModel()
                message = SettingsMessage(text: copy.reloadedMessage, isError: false)
            }

            Button(copy.saveConfigButton) {
                saveConfig()
            }
            .keyboardShortcut(.defaultAction)
        }
    }

    private var selectedProviderBinding: Binding<ProviderDraft>? {
        guard let selectedProviderID,
              let index = draft.providers.firstIndex(where: { $0.id == selectedProviderID })
        else {
            return nil
        }
        return $draft.providers[index]
    }

    private func loadFromModel() {
        draft = SettingsDraft(config: model.config)
        selectedProviderID = draft.providers.first?.id
    }

    private func addProvider() {
        let base = "openrouter-main"
        let id = uniqueID(base)
        let provider = ProviderDraft(
            id: id,
            type: .openrouter,
            name: "OpenRouter",
            credentialRef: id,
            enabled: true
        )
        draft.providers.append(provider)
        selectedProviderID = id
    }

    private func deleteSelectedProvider() {
        guard let selectedProviderID else { return }
        draft.providers.removeAll { $0.id == selectedProviderID }
        if draft.menuBarProvider == selectedProviderID {
            draft.menuBarProvider = "aggregate"
        }
        self.selectedProviderID = draft.providers.first?.id
    }

    private func saveConfig() {
        switch draft.makeConfig() {
        case let .failure(error):
            message = SettingsMessage(text: error.description, isError: true)
        case let .success(config):
            switch model.saveConfig(config) {
            case .success:
                draft = SettingsDraft(config: config)
                selectedProviderID = draft.providers.first?.id
                message = SettingsMessage(text: copy.configSavedMessage, isError: false)
            case let .failure(error):
                message = SettingsMessage(text: error.description, isError: true)
            }
        }
    }

    private func saveCredential(reference: String) {
        let trimmedRef = reference.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try credentialStore.save(secret: secret, for: trimmedRef)
            secret = ""
            message = SettingsMessage(text: copy.savedMessage(trimmedRef), isError: false)
        } catch {
            message = SettingsMessage(text: copy.saveFailedMessage(error), isError: true)
        }
    }

    private func uniqueID(_ base: String) -> String {
        var candidate = base
        var suffix = 2
        let existing = Set(draft.providers.map(\.id))
        while existing.contains(candidate) {
            candidate = "\(base)-\(suffix)"
            suffix += 1
        }
        return candidate
    }
}

private struct SettingsDraft {
    var menuBarProvider: String
    var refreshIntervalSeconds: Double
    var providers: [ProviderDraft]

    init(config: TokenBarConfig) {
        self.menuBarProvider = config.display.menuBarProvider
        self.refreshIntervalSeconds = config.display.refreshIntervalSeconds
        self.providers = config.providers.map(ProviderDraft.init)
    }

    func makeConfig() -> Result<TokenBarConfig, SettingsDraftError> {
        let providerIDs = providers.map { $0.id.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard !providerIDs.contains(where: \.isEmpty) else {
            return .failure(.invalid("Provider ID cannot be empty."))
        }
        guard Set(providerIDs).count == providerIDs.count else {
            return .failure(.invalid("Provider IDs must be unique."))
        }

        let configs = providers.map { $0.makeConfig() }
        let displayProvider = providerIDs.contains(menuBarProvider) ? menuBarProvider : "aggregate"
        return .success(
            TokenBarConfig(
                display: DisplayConfig(
                    menuBarProvider: displayProvider,
                    refreshIntervalSeconds: refreshIntervalSeconds
                ),
                providers: configs
            )
        )
    }
}

private enum SettingsDraftError: Error, CustomStringConvertible {
    case invalid(String)

    var description: String {
        switch self {
        case let .invalid(message): return message
        }
    }
}

private struct ProviderDraft: Identifiable, Equatable {
    var id: String
    var type: ProviderType
    var name: String
    var credentialRef: String
    var enabled: Bool
    var endpoint: String
    var valuePath: String
    var unit: String

    init(
        id: String,
        type: ProviderType,
        name: String,
        credentialRef: String,
        enabled: Bool,
        endpoint: String = "",
        valuePath: String = "",
        unit: String = "tokens"
    ) {
        self.id = id
        self.type = type
        self.name = name
        self.credentialRef = credentialRef
        self.enabled = enabled
        self.endpoint = endpoint
        self.valuePath = valuePath
        self.unit = unit
    }

    init(config: ProviderConfig) {
        self.id = config.id
        self.type = config.type
        self.name = config.name
        self.credentialRef = config.credentialRef
        self.enabled = config.enabled
        self.endpoint = config.endpoint?.absoluteString ?? ""
        self.valuePath = config.valuePath ?? ""
        self.unit = config.unit?.settingsValue ?? "tokens"
    }

    func makeConfig() -> ProviderConfig {
        ProviderConfig(
            id: id.trimmingCharacters(in: .whitespacesAndNewlines),
            type: type,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            credentialRef: credentialRef.trimmingCharacters(in: .whitespacesAndNewlines),
            enabled: enabled,
            endpoint: type == .genericHTTP ? URL(string: endpoint.trimmingCharacters(in: .whitespacesAndNewlines)) : nil,
            valuePath: type == .genericHTTP ? valuePath.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
            unit: type == .genericHTTP ? QuotaUnit(settingsValue: unit) : nil
        )
    }
}

private extension ProviderType {
    static let allCasesForUI: [ProviderType] = [.openai, .anthropic, .openrouter, .genericHTTP]
}

private extension QuotaUnit {
    init(settingsValue: String) {
        switch settingsValue {
        case "requests": self = .requests
        case "credits": self = .credits
        case "usd": self = .usd
        case "percent": self = .percent
        case "tokens": self = .tokens
        default: self = .custom(settingsValue)
        }
    }

    var settingsValue: String {
        switch self {
        case .tokens: return "tokens"
        case .requests: return "requests"
        case .credits: return "credits"
        case .usd: return "usd"
        case .percent: return "percent"
        case let .custom(value): return value
        }
    }
}

struct SettingsCopy {
    let windowTitle: String
    let title: String
    let subtitle: String
    let providersTitle: String
    let addProvider: String
    let deleteProvider: String
    let menuBarTitle: String
    let menuBarPickerLabel: String
    let aggregateOption: String
    let refreshInterval: String
    let providerDetailsTitle: String
    let enabledLabel: String
    let typeLabel: String
    let nameLabel: String
    let credentialTitle: String
    let credentialRefLabel: String
    let apiKeyPlaceholder: String
    let saveCredentialButton: String
    let noProviderSelected: String
    let noProviderHelp: String
    let reloadButton: String
    let saveConfigButton: String
    let configSavedMessage: String
    let reloadedMessage: String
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
        subtitle: "Manage providers, credentials, and menu bar display.",
        providersTitle: "Providers",
        addProvider: "Add provider",
        deleteProvider: "Delete provider",
        menuBarTitle: "Menu bar display",
        menuBarPickerLabel: "Show",
        aggregateOption: "Aggregate status",
        refreshInterval: "Refresh interval",
        providerDetailsTitle: "Provider details",
        enabledLabel: "Enabled",
        typeLabel: "Type",
        nameLabel: "Name",
        credentialTitle: "Keychain credential",
        credentialRefLabel: "Credential ref",
        apiKeyPlaceholder: "Paste API key",
        saveCredentialButton: "Save key",
        noProviderSelected: "No provider selected",
        noProviderHelp: "Add or select a provider to edit its settings.",
        reloadButton: "Reload",
        saveConfigButton: "Save config",
        configSavedMessage: "Configuration saved and reloaded.",
        reloadedMessage: "Configuration reloaded.",
        savedTemplate: "Saved %@ to Keychain.",
        saveFailedPrefix: "Could not save credential"
    )

    private static let chinese = SettingsCopy(
        windowTitle: "TokenBar 设置",
        title: "TokenBar 设置",
        subtitle: "管理 providers、凭据和菜单栏显示内容。",
        providersTitle: "Providers",
        addProvider: "添加 provider",
        deleteProvider: "删除 provider",
        menuBarTitle: "菜单栏显示",
        menuBarPickerLabel: "显示",
        aggregateOption: "汇总状态",
        refreshInterval: "刷新间隔",
        providerDetailsTitle: "Provider 详情",
        enabledLabel: "启用",
        typeLabel: "类型",
        nameLabel: "名称",
        credentialTitle: "钥匙串凭据",
        credentialRefLabel: "凭据引用",
        apiKeyPlaceholder: "粘贴 API key",
        saveCredentialButton: "保存 key",
        noProviderSelected: "未选择 provider",
        noProviderHelp: "添加或选择一个 provider 来编辑设置。",
        reloadButton: "重新加载",
        saveConfigButton: "保存配置",
        configSavedMessage: "配置已保存并重新加载。",
        reloadedMessage: "配置已重新加载。",
        savedTemplate: "已保存 %@ 到钥匙串。",
        saveFailedPrefix: "无法保存凭据"
    )
}

private struct SettingsMessage {
    let text: String
    let isError: Bool
}
