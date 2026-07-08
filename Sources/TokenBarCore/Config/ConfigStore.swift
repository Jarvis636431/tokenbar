import Foundation

public enum ConfigError: Error, Equatable, Sendable, CustomStringConvertible {
    case fileNotFound(URL)
    case parseError(String)
    case duplicateProviderID(String)
    case unsupportedProviderType(String)
    case nonHTTPSEndpoint(providerID: String)
    case missingGenericHTTPField(providerID: String, field: String)

    public var description: String {
        switch self {
        case let .fileNotFound(url):
            return "Configuration file not found at \(url.path)"
        case let .parseError(message):
            return "Could not parse configuration: \(message)"
        case let .duplicateProviderID(providerID):
            return "Duplicate provider id: \(providerID)"
        case let .unsupportedProviderType(type):
            return "Unsupported provider type: \(type)"
        case let .nonHTTPSEndpoint(providerID):
            return "Provider \(providerID) must use an HTTPS endpoint"
        case let .missingGenericHTTPField(providerID, field):
            return "Provider \(providerID) is missing \(field)"
        }
    }
}

public struct ConfigStore: Sendable {
    public init() {}

    public static var defaultConfigURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/TokenBar/config.yaml")
    }

    public func load(from url: URL = Self.defaultConfigURL) -> Result<TokenBarConfig, ConfigError> {
        guard let data = try? Data(contentsOf: url),
              let yaml = String(data: data, encoding: .utf8)
        else {
            return .failure(.fileNotFound(url))
        }

        return Self.parse(yaml: yaml).flatMap { config in
            let errors = ConfigValidator.validate(config)
            return errors.isEmpty ? .success(config) : .failure(errors[0])
        }
    }

    public func save(_ config: TokenBarConfig, to url: URL = Self.defaultConfigURL) -> Result<Void, ConfigError> {
        let errors = ConfigValidator.validate(config)
        guard errors.isEmpty else {
            return .failure(errors[0])
        }

        do {
            let directory = url.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try Self.render(config).write(to: url, atomically: true, encoding: .utf8)
            return .success(())
        } catch {
            return .failure(.parseError("Could not save configuration: \(error.localizedDescription)"))
        }
    }

    public static func exampleConfig() -> TokenBarConfig {
        TokenBarConfig(
            display: DisplayConfig(menuBarProvider: "aggregate", refreshIntervalSeconds: 300),
            providers: [
                ProviderConfig(
                    id: "openrouter-main",
                    type: .openrouter,
                    name: "OpenRouter",
                    credentialRef: "openrouter-main",
                    enabled: true
                )
            ]
        )
    }

    public static func render(_ config: TokenBarConfig) -> String {
        var lines: [String] = [
            "display:",
            "  menuBarProvider: \(escape(config.display.menuBarProvider))",
            "  refreshIntervalSeconds: \(Int(config.display.refreshIntervalSeconds))",
            "",
            "providers:"
        ]

        for provider in config.providers {
            lines.append("  - id: \(escape(provider.id))")
            lines.append("    type: \(provider.type.rawValue)")
            lines.append("    name: \(escape(provider.name))")
            lines.append("    credentialRef: \(escape(provider.credentialRef))")
            lines.append("    enabled: \(provider.enabled ? "true" : "false")")
            if let endpoint = provider.endpoint {
                lines.append("    endpoint: \(endpoint.absoluteString)")
            }
            if let valuePath = provider.valuePath {
                lines.append("    valuePath: \(escape(valuePath))")
            }
            if let unit = provider.unit {
                lines.append("    unit: \(renderUnit(unit))")
            }
            lines.append("")
        }

        return lines.joined(separator: "\n") + "\n"
    }

    public static func parse(yaml: String) -> Result<TokenBarConfig, ConfigError> {
        var menuBarProvider = "aggregate"
        var refreshIntervalSeconds: TimeInterval = 300
        var providers: [ProviderConfig] = []
        var currentProvider: [String: String] = [:]
        var currentProviderLines: [String: Int] = [:]
        var section: Section?

        func flushProvider() throws {
            guard !currentProvider.isEmpty else { return }
            guard let id = currentProvider["id"],
                  let typeString = currentProvider["type"],
                  let name = currentProvider["name"],
                  let credentialRef = currentProvider["credentialRef"]
            else {
                throw ConfigError.parseError("Provider is missing id, type, name, or credentialRef")
            }
            guard let type = ProviderType(rawValue: typeString) else {
                throw ConfigError.unsupportedProviderType(typeString)
            }
            let enabled: Bool
            if let rawEnabled = currentProvider["enabled"] {
                enabled = try Self.parseBool(rawEnabled, lineNumber: currentProviderLines["enabled"] ?? 0)
            } else {
                enabled = true
            }

            providers.append(
                ProviderConfig(
                    id: id,
                    type: type,
                    name: name,
                    credentialRef: credentialRef,
                    enabled: enabled,
                    endpoint: currentProvider["endpoint"].flatMap(URL.init(string:)),
                    valuePath: currentProvider["valuePath"],
                    unit: currentProvider["unit"].map(Self.parseUnit)
                )
            )
            currentProvider.removeAll()
            currentProviderLines.removeAll()
        }

        do {
            for (index, rawLine) in yaml.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
                let lineNumber = index + 1
                let trimmed = try Self.normalizedLine(String(rawLine), lineNumber: lineNumber)
                guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else { continue }

                if trimmed == "display:" {
                    try flushProvider()
                    section = .display
                    continue
                }
                if trimmed == "providers:" {
                    section = .providers
                    continue
                }

                switch section {
                case .display:
                    let pair = try Self.parseKeyValue(trimmed, lineNumber: lineNumber)
                    if pair.key == "menuBarProvider" {
                        menuBarProvider = pair.value
                    } else if pair.key == "refreshIntervalSeconds" {
                        guard let interval = TimeInterval(pair.value) else {
                            throw ConfigError.parseError("Line \(lineNumber) has invalid refreshIntervalSeconds: \(pair.value)")
                        }
                        refreshIntervalSeconds = interval
                    }
                case .providers:
                    if trimmed.hasPrefix("- ") {
                        try flushProvider()
                        let remainder = String(trimmed.dropFirst(2))
                        if !remainder.isEmpty {
                            let pair = try Self.parseKeyValue(remainder, lineNumber: lineNumber)
                            currentProvider[pair.key] = pair.value
                            currentProviderLines[pair.key] = lineNumber
                        }
                    } else {
                        let pair = try Self.parseKeyValue(trimmed, lineNumber: lineNumber)
                        currentProvider[pair.key] = pair.value
                        currentProviderLines[pair.key] = lineNumber
                    }
                case nil:
                    continue
                }
            }

            try flushProvider()
            return .success(
                TokenBarConfig(
                    display: DisplayConfig(
                        menuBarProvider: menuBarProvider,
                        refreshIntervalSeconds: refreshIntervalSeconds
                    ),
                    providers: providers
                )
            )
        } catch let error as ConfigError {
            return .failure(error)
        } catch {
            return .failure(.parseError(String(describing: error)))
        }
    }

    private static func parseKeyValue(_ line: String, lineNumber: Int) throws -> (key: String, value: String) {
        guard line.contains(":") else {
            throw ConfigError.parseError("Line \(lineNumber) is missing ':'")
        }
        let parts = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        let key = parts.first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
        let rawValue = parts.dropFirst().first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
        guard !key.isEmpty else {
            throw ConfigError.parseError("Line \(lineNumber) has an empty key")
        }
        return (key, try unquote(rawValue, lineNumber: lineNumber))
    }

    private static func normalizedLine(_ rawLine: String, lineNumber: Int) throws -> String {
        var result = ""
        var quote: Character?
        var isEscaped = false

        for character in rawLine {
            if isEscaped {
                result.append(character)
                isEscaped = false
                continue
            }
            if character == "\\" {
                result.append(character)
                isEscaped = true
                continue
            }
            if character == "\"" || character == "'" {
                if quote == character {
                    quote = nil
                } else if quote == nil, result.lastNonWhitespace == ":" {
                    quote = character
                }
                result.append(character)
                continue
            }
            if character == "#",
               quote == nil,
               result.last?.isWhitespace ?? true {
                break
            }
            result.append(character)
        }

        if let quote {
            throw ConfigError.parseError("Line \(lineNumber) has an unterminated \(quote) quote")
        }

        return result.trimmingCharacters(in: .whitespaces)
    }

    private static func unquote(_ value: String, lineNumber: Int) throws -> String {
        guard let first = value.first else { return value }
        guard first == "\"" || first == "'" else { return value }
        guard value.count >= 2, value.last == first else {
            throw ConfigError.parseError("Line \(lineNumber) has an unterminated \(first) quote")
        }

        let inner = String(value.dropFirst().dropLast())
        guard first == "\"" else { return inner }

        var result = ""
        var iterator = inner.makeIterator()
        while let character = iterator.next() {
            if character == "\\" {
                guard let escaped = iterator.next() else {
                    throw ConfigError.parseError("Line \(lineNumber) has a trailing escape")
                }
                switch escaped {
                case "\"", "\\": result.append(escaped)
                case "n": result.append("\n")
                case "t": result.append("\t")
                default: result.append(escaped)
                }
            } else {
                result.append(character)
            }
        }
        return result
    }

    private static func parseBool(_ value: String, lineNumber: Int) throws -> Bool {
        switch value.lowercased() {
        case "true": return true
        case "false": return false
        default:
            throw ConfigError.parseError("Line \(lineNumber) has invalid enabled value: \(value)")
        }
    }

    private static func parseUnit(_ rawValue: String) -> QuotaUnit {
        switch rawValue {
        case "tokens": return .tokens
        case "requests": return .requests
        case "credits": return .credits
        case "usd": return .usd
        case "percent": return .percent
        default: return .custom(rawValue)
        }
    }

    private static func renderUnit(_ unit: QuotaUnit) -> String {
        switch unit {
        case .tokens: return "tokens"
        case .requests: return "requests"
        case .credits: return "credits"
        case .usd: return "usd"
        case .percent: return "percent"
        case let .custom(value): return escape(value)
        }
    }

    private static func escape(_ value: String) -> String {
        if value.rangeOfCharacter(from: CharacterSet(charactersIn: ":#\"'")) != nil || value.contains(" ") {
            return "\"\(value.replacingOccurrences(of: "\"", with: "\\\""))\""
        }
        return value
    }

    private enum Section {
        case display
        case providers
    }
}

private extension String {
    var lastNonWhitespace: Character? {
        reversed().first { !$0.isWhitespace }
    }
}

public enum ConfigValidator {
    public static func validate(_ config: TokenBarConfig) -> [ConfigError] {
        var errors: [ConfigError] = []
        var seenIDs = Set<String>()

        for provider in config.providers {
            if seenIDs.contains(provider.id) {
                errors.append(.duplicateProviderID(provider.id))
            }
            seenIDs.insert(provider.id)

            if provider.type == .genericHTTP {
                if provider.endpoint?.scheme != "https" {
                    errors.append(.nonHTTPSEndpoint(providerID: provider.id))
                }
                if provider.valuePath == nil {
                    errors.append(.missingGenericHTTPField(providerID: provider.id, field: "valuePath"))
                }
                if provider.unit == nil {
                    errors.append(.missingGenericHTTPField(providerID: provider.id, field: "unit"))
                }
            }
        }

        return errors
    }
}
