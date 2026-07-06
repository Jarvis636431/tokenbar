import Foundation

public struct TokenBarConfig: Equatable, Sendable {
    public let display: DisplayConfig
    public let providers: [ProviderConfig]

    public init(display: DisplayConfig, providers: [ProviderConfig]) {
        self.display = display
        self.providers = providers
    }

    public var enabledProviders: [ProviderConfig] {
        providers.filter(\.enabled)
    }
}

public struct DisplayConfig: Equatable, Sendable {
    public let menuBarProvider: String
    public let refreshIntervalSeconds: TimeInterval

    public init(menuBarProvider: String = "aggregate", refreshIntervalSeconds: TimeInterval = 300) {
        self.menuBarProvider = menuBarProvider
        self.refreshIntervalSeconds = refreshIntervalSeconds
    }
}

public struct ProviderConfig: Equatable, Sendable {
    public let id: String
    public let type: ProviderType
    public let name: String
    public let credentialRef: String
    public let enabled: Bool
    public let endpoint: URL?
    public let valuePath: String?
    public let unit: QuotaUnit?

    public init(
        id: String,
        type: ProviderType,
        name: String,
        credentialRef: String,
        enabled: Bool,
        endpoint: URL? = nil,
        valuePath: String? = nil,
        unit: QuotaUnit? = nil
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
}

public enum ProviderType: String, Equatable, Sendable {
    case openai
    case anthropic
    case openrouter
    case genericHTTP = "generic-http"
}
