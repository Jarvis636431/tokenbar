import Foundation

struct AppCopy {
    let menu: MenuCopy
    let settings: SettingsCopy

    static var current: AppCopy {
        let language = Locale.preferredLanguages.first?.lowercased() ?? ""
        return language.hasPrefix("zh") ? .chinese : .english
    }

    private static let english = AppCopy(
        menu: MenuCopy(
            configErrorTitle: "Config error",
            emptyTitle: "No provider data",
            emptyDetail: "Open Settings to add providers, save API keys, then refresh.",
            refresh: "Refresh",
            refreshing: "Refreshing...",
            reloadConfig: "Reload config",
            settings: "Settings",
            quit: "Quit",
            okStatus: "OK, updated %@",
            missingCredential: "Missing credential",
            authFailed: "Authentication failed",
            rateLimited: "Rate limited",
            networkUnavailable: "Network unavailable",
            providerUnavailable: "Provider unavailable",
            invalidConfig: "Invalid config: %@",
            unsupportedMetric: "Unsupported metric: %@",
            unknown: "Unknown: %@"
        ),
        settings: .english
    )

    private static let chinese = AppCopy(
        menu: MenuCopy(
            configErrorTitle: "配置错误",
            emptyTitle: "暂无 provider 数据",
            emptyDetail: "打开设置添加 provider，保存 API key，然后刷新。",
            refresh: "刷新",
            refreshing: "刷新中...",
            reloadConfig: "重新加载配置",
            settings: "设置",
            quit: "退出",
            okStatus: "正常，更新于 %@",
            missingCredential: "缺少凭据",
            authFailed: "认证失败",
            rateLimited: "请求被限流",
            networkUnavailable: "网络不可用",
            providerUnavailable: "Provider 不可用",
            invalidConfig: "配置无效：%@",
            unsupportedMetric: "不支持的指标：%@",
            unknown: "未知错误：%@"
        ),
        settings: .chinese
    )
}

struct MenuCopy {
    let configErrorTitle: String
    let emptyTitle: String
    let emptyDetail: String
    let refresh: String
    let refreshing: String
    let reloadConfig: String
    let settings: String
    let quit: String
    let okStatus: String
    let missingCredential: String
    let authFailed: String
    let rateLimited: String
    let networkUnavailable: String
    let providerUnavailable: String
    let invalidConfig: String
    let unsupportedMetric: String
    let unknown: String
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
    let configActionsTitle: String
    let openConfigFile: String
    let revealConfig: String
    let createExampleConfig: String
    let launchAtLoginTitle: String
    let launchAtLoginHelp: String
    let launchAtLoginRequiresApproval: String
    let reloadButton: String
    let saveConfigButton: String
    let configSavedMessage: String
    let reloadedMessage: String
    let exampleCreatedMessage: String
    let configOpenedMessage: String
    let configRevealedMessage: String
    let launchAtLoginUpdatedMessage: String
    let savedTemplate: String
    let saveFailedPrefix: String

    func savedMessage(_ reference: String) -> String {
        String(format: savedTemplate, reference)
    }

    func saveFailedMessage(_ error: Error) -> String {
        "\(saveFailedPrefix): \(error)"
    }

    static let english = SettingsCopy(
        windowTitle: "TokenBar Settings",
        title: "TokenBar Settings",
        subtitle: "Manage providers, credentials, startup behavior, and menu bar display.",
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
        configActionsTitle: "Configuration file",
        openConfigFile: "Open file",
        revealConfig: "Reveal in Finder",
        createExampleConfig: "Create example",
        launchAtLoginTitle: "Launch at login",
        launchAtLoginHelp: "Available for packaged, signed app builds.",
        launchAtLoginRequiresApproval: "Requires approval in System Settings.",
        reloadButton: "Reload",
        saveConfigButton: "Save config",
        configSavedMessage: "Configuration saved and reloaded.",
        reloadedMessage: "Configuration reloaded.",
        exampleCreatedMessage: "Example configuration created.",
        configOpenedMessage: "Configuration file opened.",
        configRevealedMessage: "Configuration location revealed.",
        launchAtLoginUpdatedMessage: "Launch at login updated.",
        savedTemplate: "Saved %@ to Keychain.",
        saveFailedPrefix: "Could not save credential"
    )

    static let chinese = SettingsCopy(
        windowTitle: "TokenBar 设置",
        title: "TokenBar 设置",
        subtitle: "管理 providers、凭据、开机启动和菜单栏显示内容。",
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
        configActionsTitle: "配置文件",
        openConfigFile: "打开文件",
        revealConfig: "在 Finder 中显示",
        createExampleConfig: "创建示例",
        launchAtLoginTitle: "开机启动",
        launchAtLoginHelp: "适用于打包并签名后的 app。",
        launchAtLoginRequiresApproval: "需要在系统设置中批准。",
        reloadButton: "重新加载",
        saveConfigButton: "保存配置",
        configSavedMessage: "配置已保存并重新加载。",
        reloadedMessage: "配置已重新加载。",
        exampleCreatedMessage: "示例配置已创建。",
        configOpenedMessage: "配置文件已打开。",
        configRevealedMessage: "配置文件位置已显示。",
        launchAtLoginUpdatedMessage: "开机启动已更新。",
        savedTemplate: "已保存 %@ 到钥匙串。",
        saveFailedPrefix: "无法保存凭据"
    )
}
