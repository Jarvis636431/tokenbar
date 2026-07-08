import AppKit
import SwiftUI
import TokenBarCore

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @StateObject private var launchAtLogin = LaunchAtLoginController()

    @State private var draft = SettingsDraft(config: ConfigStore.exampleConfig())
    @State private var selectedProviderID: String?
    @State private var secret = ""
    @State private var message: SettingsMessage?

    private let credentialStore = KeychainCredentialStore()
    private let copy = AppCopy.current.settings

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header

            HStack(alignment: .top, spacing: 18) {
                providerList
                    .frame(width: 210)

                Divider()

                VStack(alignment: .leading, spacing: 16) {
                    displaySection
                    configActionsSection
                    launchAtLoginSection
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

    private var configActionsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(copy.configActionsTitle, systemImage: "doc.text")
                .font(.headline)

            HStack(spacing: 8) {
                Button(copy.openConfigFile) {
                    Task { await openConfigFile() }
                }

                Button(copy.revealConfig) {
                    Task { await revealConfig() }
                }

                Button(copy.createExampleConfig) {
                    createExampleConfig()
                }
            }
        }
    }

    private var launchAtLoginSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(copy.launchAtLoginTitle, isOn: Binding(
                get: { launchAtLogin.isEnabled },
                set: { newValue in setLaunchAtLogin(newValue) }
            ))
            .toggleStyle(.switch)

            Text(launchAtLogin.requiresApproval ? copy.launchAtLoginRequiresApproval : copy.launchAtLoginHelp)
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
                Task { await reloadConfig() }
            }

            Button(copy.saveConfigButton) {
                Task { await saveConfig() }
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

    private func saveConfig() async {
        switch draft.makeConfig() {
        case let .failure(error):
            message = SettingsMessage(text: error.description, isError: true)
        case let .success(config):
            switch await model.saveConfig(config) {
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

    private func openConfigFile() async {
        await ensureConfigFileExists()
        NSWorkspace.shared.open(ConfigStore.defaultConfigURL)
        message = SettingsMessage(text: copy.configOpenedMessage, isError: false)
    }

    private func revealConfig() async {
        await ensureConfigFileExists()
        NSWorkspace.shared.activateFileViewerSelecting([ConfigStore.defaultConfigURL])
        message = SettingsMessage(text: copy.configRevealedMessage, isError: false)
    }

    private func createExampleConfig() {
        Task {
            switch await model.createExampleConfig() {
            case .success:
                loadFromModel()
                message = SettingsMessage(text: copy.exampleCreatedMessage, isError: false)
            case let .failure(error):
                message = SettingsMessage(text: error.description, isError: true)
            }
        }
    }

    private func ensureConfigFileExists() async {
        if !FileManager.default.fileExists(atPath: ConfigStore.defaultConfigURL.path) {
            _ = await model.createExampleConfig()
        }
    }

    private func reloadConfig() async {
        await model.reloadConfig()
        loadFromModel()
        message = SettingsMessage(text: copy.reloadedMessage, isError: false)
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        switch launchAtLogin.setEnabled(enabled) {
        case .success:
            message = SettingsMessage(text: copy.launchAtLoginUpdatedMessage, isError: false)
        case let .failure(error):
            message = SettingsMessage(text: error.localizedDescription, isError: true)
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

private struct SettingsMessage {
    let text: String
    let isError: Bool
}
