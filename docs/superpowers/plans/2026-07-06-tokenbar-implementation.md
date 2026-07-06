# TokenBar Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a native macOS menu bar utility that reads configured official AI API providers, securely retrieves credentials from Keychain, refreshes quota data, and displays current provider status.

**Architecture:** Use a Swift Package with an executable macOS SwiftUI app target and a test target. Keep provider-specific API logic behind a `QuotaProvider` protocol so configuration, refresh scheduling, storage, and UI do not change when adding providers.

**Tech Stack:** Swift 5.9+, SwiftUI `MenuBarExtra`, Foundation `URLSession`, Security framework Keychain APIs, XCTest, Swift Package Manager.

## Global Constraints

- The app must be a native SwiftUI macOS app using `MenuBarExtra`.
- The app must support provider types `openai`, `anthropic`, `openrouter`, and `generic-http`.
- The app must not scrape websites or depend on browser login state.
- The app reads YAML configuration from `~/Library/Application Support/TokenBar/config.yaml`.
- API keys must be stored only in macOS Keychain.
- The app must never log API keys or write API keys to `config.yaml`.
- Built-in providers must use HTTPS endpoints.
- `generic-http` must reject non-HTTPS endpoints by default.
- Provider adapters must be testable without live network calls.
- If a provider does not expose remaining quota through an official API, show the closest reliable official metric and label it accurately.

---

## File Structure

- `Package.swift`: Swift Package definition for the app and tests.
- `Sources/TokenBarApp/TokenBarApp.swift`: SwiftUI app entry point and `MenuBarExtra`.
- `Sources/TokenBarApp/AppModel.swift`: Composition root for config, credentials, registry, scheduler, and quota store.
- `Sources/TokenBarCore/Models/ProviderConfig.swift`: Config model, display settings, validation errors.
- `Sources/TokenBarCore/Models/QuotaModels.swift`: Normalized quota snapshot, metric, unit, and status types.
- `Sources/TokenBarCore/Config/ConfigStore.swift`: Config file path resolution, YAML loading, validation.
- `Sources/TokenBarCore/Security/CredentialStore.swift`: Credential store protocol.
- `Sources/TokenBarCore/Security/KeychainCredentialStore.swift`: macOS Keychain implementation.
- `Sources/TokenBarCore/Networking/HTTPClient.swift`: HTTP abstraction and URLSession-backed implementation.
- `Sources/TokenBarCore/Providers/QuotaProvider.swift`: Provider protocol.
- `Sources/TokenBarCore/Providers/ProviderRegistry.swift`: Maps provider config to provider adapters.
- `Sources/TokenBarCore/Providers/OpenAIProvider.swift`: OpenAI official API adapter.
- `Sources/TokenBarCore/Providers/AnthropicProvider.swift`: Anthropic official API adapter.
- `Sources/TokenBarCore/Providers/OpenRouterProvider.swift`: OpenRouter official API adapter.
- `Sources/TokenBarCore/Providers/GenericHTTPProvider.swift`: Narrow custom JSON endpoint adapter.
- `Sources/TokenBarCore/Store/QuotaStore.swift`: Observable store for latest snapshots and refresh state.
- `Sources/TokenBarCore/Scheduling/RefreshScheduler.swift`: Periodic and manual refresh orchestration.
- `Sources/TokenBarApp/Views/MenuBarLabel.swift`: Compact menu bar text.
- `Sources/TokenBarApp/Views/ProviderListView.swift`: Dropdown provider status list.
- `Sources/TokenBarApp/Views/SettingsView.swift`: Minimal credential and config-location UI.
- `Tests/TokenBarCoreTests/ConfigStoreTests.swift`: Config parsing and validation tests.
- `Tests/TokenBarCoreTests/QuotaModelTests.swift`: Metric formatting and aggregate status tests.
- `Tests/TokenBarCoreTests/ProviderRegistryTests.swift`: Adapter mapping tests.
- `Tests/TokenBarCoreTests/ProviderAdapterTests.swift`: Provider decoding/error tests with fixture HTTP.
- `Tests/TokenBarCoreTests/GenericHTTPProviderTests.swift`: JSON value path and HTTPS validation tests.
- `Tests/TokenBarCoreTests/RefreshSchedulerTests.swift`: Manual refresh and error preservation tests.

---

### Task 1: Swift Package Scaffold And Core Models

**Files:**
- Create: `Package.swift`
- Create: `Sources/TokenBarCore/Models/QuotaModels.swift`
- Create: `Sources/TokenBarCore/Models/ProviderConfig.swift`
- Create: `Tests/TokenBarCoreTests/QuotaModelTests.swift`

**Interfaces:**
- Produces: `QuotaMetric`, `QuotaUnit`, `ProviderQuotaSnapshot`, `ProviderStatus`, `ProviderConfig`, `DisplayConfig`, `TokenBarConfig`.
- Later tasks rely on `QuotaMetric.formattedValue`, `ProviderQuotaSnapshot.isFresh(now:maxAge:)`, and `TokenBarConfig.enabledProviders`.

- [ ] **Step 1: Create `Package.swift`**

```swift
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TokenBar",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "TokenBarApp", targets: ["TokenBarApp"]),
        .library(name: "TokenBarCore", targets: ["TokenBarCore"])
    ],
    targets: [
        .target(
            name: "TokenBarCore",
            dependencies: []
        ),
        .executableTarget(
            name: "TokenBarApp",
            dependencies: ["TokenBarCore"]
        ),
        .testTarget(
            name: "TokenBarCoreTests",
            dependencies: ["TokenBarCore"]
        )
    ]
)
```

- [ ] **Step 2: Add failing model formatting tests**

Create `Tests/TokenBarCoreTests/QuotaModelTests.swift`:

```swift
import XCTest
@testable import TokenBarCore

final class QuotaModelTests: XCTestCase {
    func testFormatsTokenMetricCompactly() {
        let metric = QuotaMetric(label: "Remaining", value: .number(1_250_000), unit: .tokens)
        XCTAssertEqual(metric.formattedValue, "1.25M tokens")
    }

    func testFormatsCurrencyMetric() {
        let metric = QuotaMetric(label: "Balance", value: .number(12.3), unit: .usd)
        XCTAssertEqual(metric.formattedValue, "$12.30")
    }

    func testSnapshotFreshness() {
        let snapshot = ProviderQuotaSnapshot(
            providerID: "openai-main",
            displayName: "OpenAI Main",
            primaryMetric: QuotaMetric(label: "Used", value: .number(42), unit: .percent),
            secondaryMetrics: [],
            resetDate: nil,
            fetchedAt: Date(timeIntervalSince1970: 100),
            status: .ok
        )

        XCTAssertTrue(snapshot.isFresh(now: Date(timeIntervalSince1970: 200), maxAge: 300))
        XCTAssertFalse(snapshot.isFresh(now: Date(timeIntervalSince1970: 500), maxAge: 300))
    }
}
```

- [ ] **Step 3: Run tests to verify they fail**

Run: `swift test --filter QuotaModelTests`

Expected: FAIL because `TokenBarCore` models do not exist.

- [ ] **Step 4: Implement quota models**

Create `Sources/TokenBarCore/Models/QuotaModels.swift`:

```swift
import Foundation

public struct QuotaMetric: Equatable, Sendable {
    public enum Value: Equatable, Sendable {
        case number(Double)
        case text(String)
    }

    public let label: String
    public let value: Value
    public let unit: QuotaUnit

    public init(label: String, value: Value, unit: QuotaUnit) {
        self.label = label
        self.value = value
        self.unit = unit
    }

    public var formattedValue: String {
        switch (value, unit) {
        case let (.text(text), _):
            return text
        case let (.number(value), .tokens):
            return "\(Self.compact(value)) tokens"
        case let (.number(value), .requests):
            return "\(Self.compact(value)) req"
        case let (.number(value), .credits):
            return "\(Self.compact(value)) credits"
        case let (.number(value), .usd):
            return String(format: "$%.2f", value)
        case let (.number(value), .percent):
            return String(format: "%.0f%%", value)
        case let (.number(value), .custom(unit)):
            return "\(Self.compact(value)) \(unit)"
        }
    }

    private static func compact(_ value: Double) -> String {
        let absValue = abs(value)
        if absValue >= 1_000_000 {
            return String(format: "%.2fM", value / 1_000_000)
        }
        if absValue >= 1_000 {
            return String(format: "%.1fK", value / 1_000)
        }
        if value.rounded() == value {
            return String(format: "%.0f", value)
        }
        return String(format: "%.2f", value)
    }
}

public enum QuotaUnit: Equatable, Sendable {
    case tokens
    case requests
    case credits
    case usd
    case percent
    case custom(String)
}

public struct ProviderQuotaSnapshot: Equatable, Sendable {
    public let providerID: String
    public let displayName: String
    public let primaryMetric: QuotaMetric
    public let secondaryMetrics: [QuotaMetric]
    public let resetDate: Date?
    public let fetchedAt: Date
    public let status: ProviderStatus

    public init(
        providerID: String,
        displayName: String,
        primaryMetric: QuotaMetric,
        secondaryMetrics: [QuotaMetric],
        resetDate: Date?,
        fetchedAt: Date,
        status: ProviderStatus
    ) {
        self.providerID = providerID
        self.displayName = displayName
        self.primaryMetric = primaryMetric
        self.secondaryMetrics = secondaryMetrics
        self.resetDate = resetDate
        self.fetchedAt = fetchedAt
        self.status = status
    }

    public func isFresh(now: Date, maxAge: TimeInterval) -> Bool {
        now.timeIntervalSince(fetchedAt) <= maxAge
    }
}

public enum ProviderStatus: Equatable, Sendable {
    case ok
    case missingCredential
    case authFailed
    case rateLimited
    case networkUnavailable
    case providerUnavailable
    case invalidConfig(String)
    case unsupportedMetric(String)
    case unknown(String)
}
```

- [ ] **Step 5: Implement config models**

Create `Sources/TokenBarCore/Models/ProviderConfig.swift`:

```swift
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
```

- [ ] **Step 6: Run tests to verify they pass**

Run: `swift test --filter QuotaModelTests`

Expected: PASS with 3 tests.

- [ ] **Step 7: Commit**

```bash
git add Package.swift Sources Tests
git commit -m "feat: add core quota models"
```

---

### Task 2: Configuration Loading And Validation

**Files:**
- Create: `Sources/TokenBarCore/Config/ConfigStore.swift`
- Create: `Tests/TokenBarCoreTests/ConfigStoreTests.swift`

**Interfaces:**
- Consumes: `TokenBarConfig`, `DisplayConfig`, `ProviderConfig`, `ProviderType`, `QuotaUnit`.
- Produces: `ConfigStore.load(from:) -> Result<TokenBarConfig, ConfigError>` and `ConfigValidator.validate(_:) -> [ConfigError]`.

- [ ] **Step 1: Add failing config tests**

Create `Tests/TokenBarCoreTests/ConfigStoreTests.swift`:

```swift
import XCTest
@testable import TokenBarCore

final class ConfigStoreTests: XCTestCase {
    func testParsesProviderConfig() throws {
        let yaml = """
        display:
          menuBarProvider: aggregate
          refreshIntervalSeconds: 300

        providers:
          - id: openai-main
            type: openai
            name: OpenAI Main
            credentialRef: openai-main
            enabled: true
        """

        let config = try ConfigStore.parse(yaml: yaml).get()

        XCTAssertEqual(config.display.menuBarProvider, "aggregate")
        XCTAssertEqual(config.display.refreshIntervalSeconds, 300)
        XCTAssertEqual(config.providers.count, 1)
        XCTAssertEqual(config.providers[0].id, "openai-main")
        XCTAssertEqual(config.providers[0].type, .openai)
    }

    func testRejectsGenericHTTPWithoutHTTPS() throws {
        let config = TokenBarConfig(
            display: DisplayConfig(),
            providers: [
                ProviderConfig(
                    id: "local",
                    type: .genericHTTP,
                    name: "Local",
                    credentialRef: "local",
                    enabled: true,
                    endpoint: URL(string: "http://example.com/quota"),
                    valuePath: "remaining",
                    unit: .tokens
                )
            ]
        )

        let errors = ConfigValidator.validate(config)
        XCTAssertEqual(errors, [.nonHTTPSEndpoint(providerID: "local")])
    }

    func testRejectsDuplicateProviderIDs() {
        let config = TokenBarConfig(
            display: DisplayConfig(),
            providers: [
                ProviderConfig(id: "same", type: .openai, name: "A", credentialRef: "a", enabled: true),
                ProviderConfig(id: "same", type: .anthropic, name: "B", credentialRef: "b", enabled: true)
            ]
        )

        let errors = ConfigValidator.validate(config)
        XCTAssertEqual(errors, [.duplicateProviderID("same")])
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter ConfigStoreTests`

Expected: FAIL because `ConfigStore`, `ConfigValidator`, and `ConfigError` do not exist.

- [ ] **Step 3: Implement small YAML parser and validation**

Create `Sources/TokenBarCore/Config/ConfigStore.swift`:

```swift
import Foundation

public enum ConfigError: Error, Equatable, Sendable {
    case fileNotFound(URL)
    case parseError(String)
    case duplicateProviderID(String)
    case unsupportedProviderType(String)
    case nonHTTPSEndpoint(providerID: String)
    case missingGenericHTTPField(providerID: String, field: String)
}

public struct ConfigStore: Sendable {
    public init() {}

    public static var defaultConfigURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/TokenBar/config.yaml")
    }

    public func load(from url: URL = Self.defaultConfigURL) -> Result<TokenBarConfig, ConfigError> {
        guard let data = try? Data(contentsOf: url), let yaml = String(data: data, encoding: .utf8) else {
            return .failure(.fileNotFound(url))
        }
        return Self.parse(yaml: yaml).flatMap { config in
            let errors = ConfigValidator.validate(config)
            return errors.isEmpty ? .success(config) : .failure(errors[0])
        }
    }

    public static func parse(yaml: String) -> Result<TokenBarConfig, ConfigError> {
        var menuBarProvider = "aggregate"
        var refreshIntervalSeconds: TimeInterval = 300
        var providers: [ProviderConfig] = []
        var currentProvider: [String: String] = [:]
        var inProviders = false

        func flushProvider() throws {
            guard !currentProvider.isEmpty else { return }
            guard let id = currentProvider["id"],
                  let typeString = currentProvider["type"],
                  let type = ProviderType(rawValue: typeString),
                  let name = currentProvider["name"],
                  let credentialRef = currentProvider["credentialRef"] else {
                throw ConfigError.parseError("Provider is missing id, type, name, or credentialRef")
            }

            let enabled = currentProvider["enabled"].map { $0 == "true" } ?? true
            let endpoint = currentProvider["endpoint"].flatMap(URL.init(string:))
            let unit = currentProvider["unit"].map(Self.parseUnit)

            providers.append(
                ProviderConfig(
                    id: id,
                    type: type,
                    name: name,
                    credentialRef: credentialRef,
                    enabled: enabled,
                    endpoint: endpoint,
                    valuePath: currentProvider["valuePath"],
                    unit: unit
                )
            )
            currentProvider.removeAll()
        }

        do {
            for rawLine in yaml.split(separator: "\n", omittingEmptySubsequences: false) {
                let line = String(rawLine)
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                guard !trimmed.isEmpty, !trimmed.hasPrefix("#") else { continue }

                if trimmed == "providers:" {
                    inProviders = true
                    continue
                }

                if !inProviders {
                    let pair = Self.parseKeyValue(trimmed)
                    if pair.key == "menuBarProvider" { menuBarProvider = pair.value }
                    if pair.key == "refreshIntervalSeconds" { refreshIntervalSeconds = TimeInterval(pair.value) ?? 300 }
                    continue
                }

                if trimmed.hasPrefix("- ") {
                    try flushProvider()
                    let remainder = String(trimmed.dropFirst(2))
                    if !remainder.isEmpty {
                        let pair = Self.parseKeyValue(remainder)
                        currentProvider[pair.key] = pair.value
                    }
                    continue
                }

                let pair = Self.parseKeyValue(trimmed)
                currentProvider[pair.key] = pair.value
            }

            try flushProvider()
            return .success(TokenBarConfig(display: DisplayConfig(menuBarProvider: menuBarProvider, refreshIntervalSeconds: refreshIntervalSeconds), providers: providers))
        } catch let error as ConfigError {
            return .failure(error)
        } catch {
            return .failure(.parseError(String(describing: error)))
        }
    }

    private static func parseKeyValue(_ line: String) -> (key: String, value: String) {
        let parts = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
        let key = parts.first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
        let value = parts.dropFirst().first.map(String.init)?.trimmingCharacters(in: .whitespaces) ?? ""
        return (key, value.trimmingCharacters(in: CharacterSet(charactersIn: "\"'")))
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
```

- [ ] **Step 4: Run tests to verify they pass**

Run: `swift test --filter ConfigStoreTests`

Expected: PASS with 3 tests.

- [ ] **Step 5: Commit**

```bash
git add Sources/TokenBarCore/Config Tests/TokenBarCoreTests/ConfigStoreTests.swift
git commit -m "feat: add config loading validation"
```

---

### Task 3: Credential Store And HTTP Client

**Files:**
- Create: `Sources/TokenBarCore/Security/CredentialStore.swift`
- Create: `Sources/TokenBarCore/Security/KeychainCredentialStore.swift`
- Create: `Sources/TokenBarCore/Networking/HTTPClient.swift`
- Create: `Tests/TokenBarCoreTests/HTTPClientTests.swift`

**Interfaces:**
- Produces: `CredentialStore`, `InMemoryCredentialStore`, `KeychainCredentialStore`, `HTTPClient`, `HTTPRequest`, `HTTPResponse`, `HTTPClientError`, `URLSessionHTTPClient`.
- Later provider tasks consume these interfaces.

- [ ] **Step 1: Add failing HTTP redaction tests**

Create `Tests/TokenBarCoreTests/HTTPClientTests.swift`:

```swift
import XCTest
@testable import TokenBarCore

final class HTTPClientTests: XCTestCase {
    func testRequestDescriptionRedactsAuthorizationHeader() {
        let request = HTTPRequest(
            url: URL(string: "https://api.example.com/quota")!,
            method: "GET",
            headers: ["Authorization": "Bearer secret", "X-Test": "ok"],
            body: nil
        )

        XCTAssertEqual(request.redactedDescription, "GET https://api.example.com/quota Authorization=<redacted> X-Test=ok")
    }

    func testInMemoryCredentialStoreReturnsStoredSecret() throws {
        let store = InMemoryCredentialStore(values: ["openai-main": "sk-test"])
        XCTAssertEqual(try store.secret(for: "openai-main"), "sk-test")
    }

    func testInMemoryCredentialStoreThrowsWhenMissing() {
        let store = InMemoryCredentialStore(values: [:])
        XCTAssertThrowsError(try store.secret(for: "missing")) { error in
            XCTAssertEqual(error as? CredentialError, .missingCredential("missing"))
        }
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter HTTPClientTests`

Expected: FAIL because security and networking types do not exist.

- [ ] **Step 3: Implement credential protocol and test store**

Create `Sources/TokenBarCore/Security/CredentialStore.swift`:

```swift
import Foundation

public protocol CredentialStore: Sendable {
    func secret(for reference: String) throws -> String
    func save(secret: String, for reference: String) throws
}

public enum CredentialError: Error, Equatable, Sendable {
    case missingCredential(String)
    case keychainError(OSStatus)
}

public final class InMemoryCredentialStore: CredentialStore, @unchecked Sendable {
    private var values: [String: String]

    public init(values: [String: String]) {
        self.values = values
    }

    public func secret(for reference: String) throws -> String {
        guard let value = values[reference], !value.isEmpty else {
            throw CredentialError.missingCredential(reference)
        }
        return value
    }

    public func save(secret: String, for reference: String) throws {
        values[reference] = secret
    }
}
```

- [ ] **Step 4: Implement Keychain-backed credential store**

Create `Sources/TokenBarCore/Security/KeychainCredentialStore.swift`:

```swift
import Foundation
import Security

public struct KeychainCredentialStore: CredentialStore {
    private let service: String

    public init(service: String = "TokenBar") {
        self.service = service
    }

    public func secret(for reference: String) throws -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: reference,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status != errSecItemNotFound else { throw CredentialError.missingCredential(reference) }
        guard status == errSecSuccess, let data = item as? Data, let secret = String(data: data, encoding: .utf8) else {
            throw CredentialError.keychainError(status)
        }
        return secret
    }

    public func save(secret: String, for reference: String) throws {
        let data = Data(secret.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: reference
        ]

        let attributes: [String: Any] = [
            kSecValueData as String: data
        ]

        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecSuccess { return }
        if updateStatus != errSecItemNotFound {
            throw CredentialError.keychainError(updateStatus)
        }

        var addQuery = query
        addQuery[kSecValueData as String] = data
        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            throw CredentialError.keychainError(addStatus)
        }
    }
}
```

- [ ] **Step 5: Implement HTTP abstractions**

Create `Sources/TokenBarCore/Networking/HTTPClient.swift`:

```swift
import Foundation

public struct HTTPRequest: Equatable, Sendable {
    public let url: URL
    public let method: String
    public let headers: [String: String]
    public let body: Data?

    public init(url: URL, method: String = "GET", headers: [String: String] = [:], body: Data? = nil) {
        self.url = url
        self.method = method
        self.headers = headers
        self.body = body
    }

    public var redactedDescription: String {
        let headerText = headers
            .sorted { $0.key < $1.key }
            .map { key, value in
                key.caseInsensitiveCompare("Authorization") == .orderedSame ? "\(key)=<redacted>" : "\(key)=\(value)"
            }
            .joined(separator: " ")
        return "\(method) \(url.absoluteString) \(headerText)".trimmingCharacters(in: .whitespaces)
    }
}

public struct HTTPResponse: Equatable, Sendable {
    public let statusCode: Int
    public let data: Data
    public let headers: [String: String]

    public init(statusCode: Int, data: Data, headers: [String: String] = [:]) {
        self.statusCode = statusCode
        self.data = data
        self.headers = headers
    }
}

public enum HTTPClientError: Error, Equatable, Sendable {
    case transport(String)
    case invalidResponse
}

public protocol HTTPClient: Sendable {
    func send(_ request: HTTPRequest) async throws -> HTTPResponse
}

public struct URLSessionHTTPClient: HTTPClient {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        var urlRequest = URLRequest(url: request.url)
        urlRequest.httpMethod = request.method
        urlRequest.httpBody = request.body
        request.headers.forEach { urlRequest.setValue($0.value, forHTTPHeaderField: $0.key) }

        do {
            let (data, response) = try await session.data(for: urlRequest)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw HTTPClientError.invalidResponse
            }
            let headers = httpResponse.allHeaderFields.reduce(into: [String: String]()) { result, item in
                if let key = item.key as? String, let value = item.value as? String {
                    result[key] = value
                }
            }
            return HTTPResponse(statusCode: httpResponse.statusCode, data: data, headers: headers)
        } catch let error as HTTPClientError {
            throw error
        } catch {
            throw HTTPClientError.transport(error.localizedDescription)
        }
    }
}

public final class FixtureHTTPClient: HTTPClient, @unchecked Sendable {
    public private(set) var requests: [HTTPRequest] = []
    private let response: Result<HTTPResponse, Error>

    public init(response: Result<HTTPResponse, Error>) {
        self.response = response
    }

    public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
        requests.append(request)
        return try response.get()
    }
}
```

- [ ] **Step 6: Run tests to verify they pass**

Run: `swift test --filter HTTPClientTests`

Expected: PASS with 3 tests.

- [ ] **Step 7: Commit**

```bash
git add Sources/TokenBarCore/Security Sources/TokenBarCore/Networking Tests/TokenBarCoreTests/HTTPClientTests.swift
git commit -m "feat: add credentials and http client"
```

---

### Task 4: Provider Registry And Generic HTTP Provider

**Files:**
- Create: `Sources/TokenBarCore/Providers/QuotaProvider.swift`
- Create: `Sources/TokenBarCore/Providers/ProviderRegistry.swift`
- Create: `Sources/TokenBarCore/Providers/GenericHTTPProvider.swift`
- Create: `Tests/TokenBarCoreTests/ProviderRegistryTests.swift`
- Create: `Tests/TokenBarCoreTests/GenericHTTPProviderTests.swift`

**Interfaces:**
- Consumes: config, credential, HTTP, quota models.
- Produces: `QuotaProvider.fetchQuota(now:) async -> ProviderQuotaSnapshot`, `ProviderRegistry.makeProvider(for:)`.

- [ ] **Step 1: Add failing provider tests**

Create `Tests/TokenBarCoreTests/GenericHTTPProviderTests.swift`:

```swift
import XCTest
@testable import TokenBarCore

final class GenericHTTPProviderTests: XCTestCase {
    func testFetchesConfiguredJSONValue() async throws {
        let config = ProviderConfig(
            id: "internal",
            type: .genericHTTP,
            name: "Internal",
            credentialRef: "internal",
            enabled: true,
            endpoint: URL(string: "https://example.com/quota")!,
            valuePath: "data.remaining_tokens",
            unit: .tokens
        )
        let http = FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 200, data: #"{"data":{"remaining_tokens":1250000}}"#.data(using: .utf8)!)))
        let provider = GenericHTTPProvider(config: config, credentialStore: InMemoryCredentialStore(values: ["internal": "secret"]), httpClient: http)

        let snapshot = await provider.fetchQuota(now: Date(timeIntervalSince1970: 100))

        XCTAssertEqual(snapshot.status, .ok)
        XCTAssertEqual(snapshot.primaryMetric.formattedValue, "1.25M tokens")
        XCTAssertEqual(http.requests.first?.headers["Authorization"], "Bearer secret")
    }

    func testReturnsAuthFailedFor401() async throws {
        let config = ProviderConfig(
            id: "internal",
            type: .genericHTTP,
            name: "Internal",
            credentialRef: "internal",
            enabled: true,
            endpoint: URL(string: "https://example.com/quota")!,
            valuePath: "remaining",
            unit: .tokens
        )
        let http = FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 401, data: Data())))
        let provider = GenericHTTPProvider(config: config, credentialStore: InMemoryCredentialStore(values: ["internal": "secret"]), httpClient: http)

        let snapshot = await provider.fetchQuota(now: Date())

        XCTAssertEqual(snapshot.status, .authFailed)
    }
}
```

Create `Tests/TokenBarCoreTests/ProviderRegistryTests.swift`:

```swift
import XCTest
@testable import TokenBarCore

final class ProviderRegistryTests: XCTestCase {
    func testCreatesGenericHTTPProvider() throws {
        let registry = ProviderRegistry(
            credentialStore: InMemoryCredentialStore(values: ["internal": "secret"]),
            httpClient: FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 200, data: Data())))
        )
        let config = ProviderConfig(
            id: "internal",
            type: .genericHTTP,
            name: "Internal",
            credentialRef: "internal",
            enabled: true,
            endpoint: URL(string: "https://example.com/quota")!,
            valuePath: "remaining",
            unit: .tokens
        )

        let provider = try registry.makeProvider(for: config)

        XCTAssertTrue(provider is GenericHTTPProvider)
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter GenericHTTPProviderTests --filter ProviderRegistryTests`

Expected: FAIL because provider interfaces do not exist. If SwiftPM accepts only one filter, run `swift test --filter GenericHTTPProviderTests` and `swift test --filter ProviderRegistryTests` separately.

- [ ] **Step 3: Implement provider protocol and registry**

Create `Sources/TokenBarCore/Providers/QuotaProvider.swift`:

```swift
import Foundation

public protocol QuotaProvider: Sendable {
    var providerID: String { get }
    func fetchQuota(now: Date) async -> ProviderQuotaSnapshot
}
```

Create `Sources/TokenBarCore/Providers/ProviderRegistry.swift`:

```swift
import Foundation

public enum ProviderRegistryError: Error, Equatable, Sendable {
    case unsupportedProvider(ProviderType)
}

public struct ProviderRegistry: Sendable {
    private let credentialStore: CredentialStore
    private let httpClient: HTTPClient

    public init(credentialStore: CredentialStore, httpClient: HTTPClient) {
        self.credentialStore = credentialStore
        self.httpClient = httpClient
    }

    public func makeProvider(for config: ProviderConfig) throws -> QuotaProvider {
        switch config.type {
        case .genericHTTP:
            return GenericHTTPProvider(config: config, credentialStore: credentialStore, httpClient: httpClient)
        case .openai:
            return OpenAIProvider(config: config, credentialStore: credentialStore, httpClient: httpClient)
        case .anthropic:
            return AnthropicProvider(config: config, credentialStore: credentialStore, httpClient: httpClient)
        case .openrouter:
            return OpenRouterProvider(config: config, credentialStore: credentialStore, httpClient: httpClient)
        }
    }
}
```

- [ ] **Step 4: Implement Generic HTTP provider**

Create `Sources/TokenBarCore/Providers/GenericHTTPProvider.swift`:

```swift
import Foundation

public struct GenericHTTPProvider: QuotaProvider {
    public let providerID: String
    private let config: ProviderConfig
    private let credentialStore: CredentialStore
    private let httpClient: HTTPClient

    public init(config: ProviderConfig, credentialStore: CredentialStore, httpClient: HTTPClient) {
        self.providerID = config.id
        self.config = config
        self.credentialStore = credentialStore
        self.httpClient = httpClient
    }

    public func fetchQuota(now: Date) async -> ProviderQuotaSnapshot {
        guard let endpoint = config.endpoint, endpoint.scheme == "https" else {
            return failure(now: now, status: .invalidConfig("generic-http requires an HTTPS endpoint"))
        }
        guard let valuePath = config.valuePath, let unit = config.unit else {
            return failure(now: now, status: .invalidConfig("generic-http requires valuePath and unit"))
        }

        let secret: String
        do {
            secret = try credentialStore.secret(for: config.credentialRef)
        } catch {
            return failure(now: now, status: .missingCredential)
        }

        do {
            let response = try await httpClient.send(HTTPRequest(url: endpoint, headers: ["Authorization": "Bearer \(secret)"]))
            guard response.statusCode != 401 && response.statusCode != 403 else {
                return failure(now: now, status: .authFailed)
            }
            guard response.statusCode != 429 else {
                return failure(now: now, status: .rateLimited)
            }
            guard (200..<300).contains(response.statusCode) else {
                return failure(now: now, status: .providerUnavailable)
            }

            let object = try JSONSerialization.jsonObject(with: response.data)
            guard let value = Self.value(at: valuePath, in: object) else {
                return failure(now: now, status: .unsupportedMetric("Missing value at \(valuePath)"))
            }

            let metricValue: QuotaMetric.Value
            if let number = value as? NSNumber {
                metricValue = .number(number.doubleValue)
            } else if let text = value as? String {
                metricValue = .text(text)
            } else {
                return failure(now: now, status: .unsupportedMetric("Value at \(valuePath) is not a number or string"))
            }

            return ProviderQuotaSnapshot(
                providerID: config.id,
                displayName: config.name,
                primaryMetric: QuotaMetric(label: "Remaining", value: metricValue, unit: unit),
                secondaryMetrics: [],
                resetDate: nil,
                fetchedAt: now,
                status: .ok
            )
        } catch {
            return failure(now: now, status: .networkUnavailable)
        }
    }

    private func failure(now: Date, status: ProviderStatus) -> ProviderQuotaSnapshot {
        ProviderQuotaSnapshot(
            providerID: config.id,
            displayName: config.name,
            primaryMetric: QuotaMetric(label: "Status", value: .text("Unavailable"), unit: .custom("")),
            secondaryMetrics: [],
            resetDate: nil,
            fetchedAt: now,
            status: status
        )
    }

    private static func value(at path: String, in object: Any) -> Any? {
        path.split(separator: ".").reduce(object as Any?) { current, part in
            guard let dictionary = current as? [String: Any] else { return nil }
            return dictionary[String(part)]
        }
    }
}
```

- [ ] **Step 5: Add temporary built-in provider stubs so registry compiles**

Create `Sources/TokenBarCore/Providers/OpenAIProvider.swift`:

```swift
import Foundation

public struct OpenAIProvider: QuotaProvider {
    public let providerID: String
    private let config: ProviderConfig

    public init(config: ProviderConfig, credentialStore: CredentialStore, httpClient: HTTPClient) {
        self.providerID = config.id
        self.config = config
    }

    public func fetchQuota(now: Date) async -> ProviderQuotaSnapshot {
        ProviderQuotaSnapshot(
            providerID: config.id,
            displayName: config.name,
            primaryMetric: QuotaMetric(label: "Usage", value: .text("Official usage API not configured"), unit: .custom("")),
            secondaryMetrics: [],
            resetDate: nil,
            fetchedAt: now,
            status: .unsupportedMetric("OpenAI adapter needs official endpoint verification")
        )
    }
}
```

Create `Sources/TokenBarCore/Providers/AnthropicProvider.swift`:

```swift
import Foundation

public struct AnthropicProvider: QuotaProvider {
    public let providerID: String
    private let config: ProviderConfig

    public init(config: ProviderConfig, credentialStore: CredentialStore, httpClient: HTTPClient) {
        self.providerID = config.id
        self.config = config
    }

    public func fetchQuota(now: Date) async -> ProviderQuotaSnapshot {
        ProviderQuotaSnapshot(
            providerID: config.id,
            displayName: config.name,
            primaryMetric: QuotaMetric(label: "Usage", value: .text("Official usage API not configured"), unit: .custom("")),
            secondaryMetrics: [],
            resetDate: nil,
            fetchedAt: now,
            status: .unsupportedMetric("Anthropic adapter needs official endpoint verification")
        )
    }
}
```

Create `Sources/TokenBarCore/Providers/OpenRouterProvider.swift`:

```swift
import Foundation

public struct OpenRouterProvider: QuotaProvider {
    public let providerID: String
    private let config: ProviderConfig

    public init(config: ProviderConfig, credentialStore: CredentialStore, httpClient: HTTPClient) {
        self.providerID = config.id
        self.config = config
    }

    public func fetchQuota(now: Date) async -> ProviderQuotaSnapshot {
        ProviderQuotaSnapshot(
            providerID: config.id,
            displayName: config.name,
            primaryMetric: QuotaMetric(label: "Usage", value: .text("Official usage API not configured"), unit: .custom("")),
            secondaryMetrics: [],
            resetDate: nil,
            fetchedAt: now,
            status: .unsupportedMetric("OpenRouter adapter needs official endpoint verification")
        )
    }
}
```

- [ ] **Step 6: Run tests to verify they pass**

Run: `swift test --filter GenericHTTPProviderTests`

Expected: PASS with 2 tests.

Run: `swift test --filter ProviderRegistryTests`

Expected: PASS with 1 test.

- [ ] **Step 7: Commit**

```bash
git add Sources/TokenBarCore/Providers Tests/TokenBarCoreTests/GenericHTTPProviderTests.swift Tests/TokenBarCoreTests/ProviderRegistryTests.swift
git commit -m "feat: add provider registry generic http"
```

---

### Task 5: Built-In Provider Adapters

**Files:**
- Modify: `Sources/TokenBarCore/Providers/OpenAIProvider.swift`
- Modify: `Sources/TokenBarCore/Providers/AnthropicProvider.swift`
- Modify: `Sources/TokenBarCore/Providers/OpenRouterProvider.swift`
- Create: `Tests/TokenBarCoreTests/ProviderAdapterTests.swift`

**Interfaces:**
- Consumes: `HTTPClient`, `CredentialStore`, `ProviderConfig`, `ProviderQuotaSnapshot`.
- Produces: working built-in provider adapters that call verified official endpoints.

- [ ] **Step 1: Record verified official endpoint decisions**

Use these implementation decisions, verified against official documentation on 2026-07-06:

- OpenAI: use `GET https://api.openai.com/v1/organization/costs` as the official cost metric. The API reference exposes `GET /organization/costs`; response results include `amount.currency` and `amount.value`. It is a spend metric, not a remaining-token metric.
- Anthropic: use `GET https://api.anthropic.com/v1/organizations/usage_report/messages` with `starting_at`, `ending_at`, and `bucket_width=1d`. The API requires `anthropic-version: 2023-06-01` and an admin API key in `x-api-key`. It is a usage/cost metric, not a remaining-token metric.
- OpenRouter: use `GET https://openrouter.ai/api/v1/credits`. The OpenAPI spec marks this as `getCredits`, requires a management key, and returns `data.total_credits` and `data.total_usage`; remaining credit is `total_credits - total_usage`.

- [ ] **Step 2: Add failing adapter decoding tests**

Create `Tests/TokenBarCoreTests/ProviderAdapterTests.swift`:

```swift
import XCTest
@testable import TokenBarCore

final class ProviderAdapterTests: XCTestCase {
    func testOpenAICostsResponse() async {
        let data = #"{"data":[{"results":[{"amount":{"currency":"usd","value":1.25}}]}]}"#.data(using: .utf8)!
        let http = FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 200, data: data)))
        let provider = OpenAIProvider(
            config: ProviderConfig(id: "openai", type: .openai, name: "OpenAI", credentialRef: "openai", enabled: true),
            credentialStore: InMemoryCredentialStore(values: ["openai": "key"]),
            httpClient: http
        )

        let snapshot = await provider.fetchQuota(now: Date(timeIntervalSince1970: 100))

        XCTAssertEqual(snapshot.status, .ok)
        XCTAssertEqual(snapshot.primaryMetric.label, "Spend")
        XCTAssertEqual(snapshot.primaryMetric.formattedValue, "$1.25")
    }

    func testAnthropicUsageResponse() async {
        let data = #"{"data":[{"starting_at":"2026-07-01T00:00:00Z","ending_at":"2026-07-02T00:00:00Z","results":[{"input_tokens":100,"output_tokens":50}]}]}"#.data(using: .utf8)!
        let http = FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 200, data: data)))
        let provider = AnthropicProvider(
            config: ProviderConfig(id: "anthropic", type: .anthropic, name: "Anthropic", credentialRef: "anthropic", enabled: true),
            credentialStore: InMemoryCredentialStore(values: ["anthropic": "key"]),
            httpClient: http
        )

        let snapshot = await provider.fetchQuota(now: Date(timeIntervalSince1970: 100))

        XCTAssertEqual(snapshot.status, .ok)
        XCTAssertEqual(snapshot.primaryMetric.label, "Tokens Used")
        XCTAssertEqual(snapshot.primaryMetric.formattedValue, "150 tokens")
    }

    func testOpenRouterCreditsResponse() async {
        let data = #"{"data":{"total_credits":10.0,"total_usage":2.5}}"#.data(using: .utf8)!
        let http = FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 200, data: data)))
        let provider = OpenRouterProvider(
            config: ProviderConfig(id: "openrouter", type: .openrouter, name: "OpenRouter", credentialRef: "openrouter", enabled: true),
            credentialStore: InMemoryCredentialStore(values: ["openrouter": "key"]),
            httpClient: http
        )

        let snapshot = await provider.fetchQuota(now: Date(timeIntervalSince1970: 100))

        XCTAssertEqual(snapshot.status, .ok)
        XCTAssertEqual(snapshot.primaryMetric.label, "Remaining")
        XCTAssertEqual(snapshot.primaryMetric.formattedValue, "$7.50")
    }

    func testBuiltInProviderMaps401ToAuthFailed() async {
        let http = FixtureHTTPClient(response: .success(HTTPResponse(statusCode: 401, data: Data())))
        let provider = OpenRouterProvider(
            config: ProviderConfig(id: "openrouter", type: .openrouter, name: "OpenRouter", credentialRef: "openrouter", enabled: true),
            credentialStore: InMemoryCredentialStore(values: ["openrouter": "key"]),
            httpClient: http
        )

        let snapshot = await provider.fetchQuota(now: Date())

        XCTAssertEqual(snapshot.status, .authFailed)
    }
}
```

- [ ] **Step 3: Run tests to verify they fail**

Run: `swift test --filter ProviderAdapterTests`

Expected: FAIL because temporary adapter stubs return `.unsupportedMetric`.

- [ ] **Step 4: Implement OpenRouter adapter first**

Modify `Sources/TokenBarCore/Providers/OpenRouterProvider.swift`:

```swift
import Foundation

public struct OpenRouterProvider: QuotaProvider {
    public let providerID: String
    private let config: ProviderConfig
    private let credentialStore: CredentialStore
    private let httpClient: HTTPClient
    private let endpoint = URL(string: "https://openrouter.ai/api/v1/credits")!

    public init(config: ProviderConfig, credentialStore: CredentialStore, httpClient: HTTPClient) {
        self.providerID = config.id
        self.config = config
        self.credentialStore = credentialStore
        self.httpClient = httpClient
    }

    public func fetchQuota(now: Date) async -> ProviderQuotaSnapshot {
        let secret: String
        do {
            secret = try credentialStore.secret(for: config.credentialRef)
        } catch {
            return failure(now: now, status: .missingCredential)
        }

        do {
            let response = try await httpClient.send(HTTPRequest(url: endpoint, headers: ["Authorization": "Bearer \(secret)"]))
            guard response.statusCode != 401 && response.statusCode != 403 else { return failure(now: now, status: .authFailed) }
            guard response.statusCode != 429 else { return failure(now: now, status: .rateLimited) }
            guard (200..<300).contains(response.statusCode) else { return failure(now: now, status: .providerUnavailable) }

            let decoded = try JSONDecoder().decode(OpenRouterCreditsResponse.self, from: response.data)
            let remaining = decoded.data.totalCredits - decoded.data.totalUsage
            return ProviderQuotaSnapshot(
                providerID: config.id,
                displayName: config.name,
                primaryMetric: QuotaMetric(label: "Remaining", value: .number(remaining), unit: .usd),
                secondaryMetrics: [
                    QuotaMetric(label: "Total Credits", value: .number(decoded.data.totalCredits), unit: .usd),
                    QuotaMetric(label: "Total Usage", value: .number(decoded.data.totalUsage), unit: .usd)
                ],
                resetDate: nil,
                fetchedAt: now,
                status: .ok
            )
        } catch {
            return failure(now: now, status: .networkUnavailable)
        }
    }

    private func failure(now: Date, status: ProviderStatus) -> ProviderQuotaSnapshot {
        ProviderQuotaSnapshot(
            providerID: config.id,
            displayName: config.name,
            primaryMetric: QuotaMetric(label: "Status", value: .text("Unavailable"), unit: .custom("")),
            secondaryMetrics: [],
            resetDate: nil,
            fetchedAt: now,
            status: status
        )
    }
}

private struct OpenRouterCreditsResponse: Decodable {
    let data: DataPayload

    struct DataPayload: Decodable {
        let totalCredits: Double
        let totalUsage: Double

        enum CodingKeys: String, CodingKey {
            case totalCredits = "total_credits"
            case totalUsage = "total_usage"
        }
    }
}
```

- [ ] **Step 5: Implement OpenAI adapter for cost metric**

Modify `Sources/TokenBarCore/Providers/OpenAIProvider.swift`:

```swift
import Foundation

public struct OpenAIProvider: QuotaProvider {
    public let providerID: String
    private let config: ProviderConfig
    private let credentialStore: CredentialStore
    private let httpClient: HTTPClient
    private let endpoint = URL(string: "https://api.openai.com/v1/organization/costs")!

    public init(config: ProviderConfig, credentialStore: CredentialStore, httpClient: HTTPClient) {
        self.providerID = config.id
        self.config = config
        self.credentialStore = credentialStore
        self.httpClient = httpClient
    }

    public func fetchQuota(now: Date) async -> ProviderQuotaSnapshot {
        let secret: String
        do {
            secret = try credentialStore.secret(for: config.credentialRef)
        } catch {
            return failure(now: now, status: .missingCredential)
        }

        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
        let end = Int(now.timeIntervalSince1970)
        let start = end - 30 * 24 * 60 * 60
        components.queryItems = [
            URLQueryItem(name: "start_time", value: String(start)),
            URLQueryItem(name: "end_time", value: String(end)),
            URLQueryItem(name: "bucket_width", value: "1d")
        ]

        do {
            let response = try await httpClient.send(HTTPRequest(url: components.url!, headers: ["Authorization": "Bearer \(secret)"]))
            guard response.statusCode != 401 && response.statusCode != 403 else { return failure(now: now, status: .authFailed) }
            guard response.statusCode != 429 else { return failure(now: now, status: .rateLimited) }
            guard (200..<300).contains(response.statusCode) else { return failure(now: now, status: .providerUnavailable) }

            let decoded = try JSONDecoder().decode(OpenAICostsResponse.self, from: response.data)
            let total = decoded.data.flatMap(\.results).compactMap(\.amount?.value).reduce(0, +)
            return ProviderQuotaSnapshot(
                providerID: config.id,
                displayName: config.name,
                primaryMetric: QuotaMetric(label: "Spend", value: .number(total), unit: .usd),
                secondaryMetrics: [
                    QuotaMetric(label: "Window", value: .text("Last 30 days"), unit: .custom(""))
                ],
                resetDate: nil,
                fetchedAt: now,
                status: .ok
            )
        } catch {
            return failure(now: now, status: .networkUnavailable)
        }
    }

    private func failure(now: Date, status: ProviderStatus) -> ProviderQuotaSnapshot {
        ProviderQuotaSnapshot(providerID: config.id, displayName: config.name, primaryMetric: QuotaMetric(label: "Status", value: .text("Unavailable"), unit: .custom("")), secondaryMetrics: [], resetDate: nil, fetchedAt: now, status: status)
    }
}

private struct OpenAICostsResponse: Decodable {
    let data: [Bucket]

    struct Bucket: Decodable {
        let results: [Result]
    }

    struct Result: Decodable {
        let amount: Amount?
    }

    struct Amount: Decodable {
        let currency: String?
        let value: Double
    }
}
```

- [ ] **Step 6: Implement Anthropic adapter for usage metric**

Modify `Sources/TokenBarCore/Providers/AnthropicProvider.swift`:

```swift
import Foundation

public struct AnthropicProvider: QuotaProvider {
    public let providerID: String
    private let config: ProviderConfig
    private let credentialStore: CredentialStore
    private let httpClient: HTTPClient
    private let endpoint = URL(string: "https://api.anthropic.com/v1/organizations/usage_report/messages")!

    public init(config: ProviderConfig, credentialStore: CredentialStore, httpClient: HTTPClient) {
        self.providerID = config.id
        self.config = config
        self.credentialStore = credentialStore
        self.httpClient = httpClient
    }

    public func fetchQuota(now: Date) async -> ProviderQuotaSnapshot {
        let secret: String
        do {
            secret = try credentialStore.secret(for: config.credentialRef)
        } catch {
            return failure(now: now, status: .missingCredential)
        }

        let formatter = ISO8601DateFormatter()
        let endingAt = now
        let startingAt = Calendar(identifier: .gregorian).date(byAdding: .day, value: -30, to: endingAt) ?? endingAt
        var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "starting_at", value: formatter.string(from: startingAt)),
            URLQueryItem(name: "ending_at", value: formatter.string(from: endingAt)),
            URLQueryItem(name: "bucket_width", value: "1d")
        ]

        do {
            let response = try await httpClient.send(HTTPRequest(url: components.url!, headers: [
                "x-api-key": secret,
                "anthropic-version": "2023-06-01"
            ]))
            guard response.statusCode != 401 && response.statusCode != 403 else { return failure(now: now, status: .authFailed) }
            guard response.statusCode != 429 else { return failure(now: now, status: .rateLimited) }
            guard (200..<300).contains(response.statusCode) else { return failure(now: now, status: .providerUnavailable) }

            let decoded = try JSONDecoder().decode(AnthropicUsageResponse.self, from: response.data)
            let input = decoded.data.flatMap(\.results).map(\.inputTokens).reduce(0, +)
            let output = decoded.data.flatMap(\.results).map(\.outputTokens).reduce(0, +)
            return ProviderQuotaSnapshot(
                providerID: config.id,
                displayName: config.name,
                primaryMetric: QuotaMetric(label: "Tokens Used", value: .number(Double(input + output)), unit: .tokens),
                secondaryMetrics: [
                    QuotaMetric(label: "Input", value: .number(Double(input)), unit: .tokens),
                    QuotaMetric(label: "Output", value: .number(Double(output)), unit: .tokens)
                ],
                resetDate: nil,
                fetchedAt: now,
                status: .ok
            )
        } catch {
            return failure(now: now, status: .networkUnavailable)
        }
    }

    private func failure(now: Date, status: ProviderStatus) -> ProviderQuotaSnapshot {
        ProviderQuotaSnapshot(providerID: config.id, displayName: config.name, primaryMetric: QuotaMetric(label: "Status", value: .text("Unavailable"), unit: .custom("")), secondaryMetrics: [], resetDate: nil, fetchedAt: now, status: status)
    }
}

private struct AnthropicUsageResponse: Decodable {
    let data: [Bucket]

    struct Bucket: Decodable {
        let results: [Result]
    }

    struct Result: Decodable {
        let inputTokens: Int
        let outputTokens: Int

        enum CodingKeys: String, CodingKey {
            case inputTokens = "input_tokens"
            case outputTokens = "output_tokens"
        }
    }
}
```

- [ ] **Step 7: Run tests to verify they pass**

Run: `swift test --filter ProviderAdapterTests`

Expected: PASS with all adapter fixture tests.

- [ ] **Step 8: Commit**

```bash
git add Sources/TokenBarCore/Providers Tests/TokenBarCoreTests/ProviderAdapterTests.swift
git commit -m "feat: add built in provider adapters"
```

---

### Task 6: Quota Store And Refresh Scheduler

**Files:**
- Create: `Sources/TokenBarCore/Store/QuotaStore.swift`
- Create: `Sources/TokenBarCore/Scheduling/RefreshScheduler.swift`
- Create: `Tests/TokenBarCoreTests/RefreshSchedulerTests.swift`

**Interfaces:**
- Consumes: `QuotaProvider`.
- Produces: `QuotaStore.snapshots`, `QuotaStore.menuBarTitle(now:maxAge:)`, `RefreshScheduler.refreshOnce(now:) async`.

- [ ] **Step 1: Add failing store and scheduler tests**

Create `Tests/TokenBarCoreTests/RefreshSchedulerTests.swift`:

```swift
import XCTest
@testable import TokenBarCore

final class RefreshSchedulerTests: XCTestCase {
    func testRefreshStoresSnapshots() async {
        let store = QuotaStore()
        let provider = StubQuotaProvider(snapshot: ProviderQuotaSnapshot(
            providerID: "openrouter",
            displayName: "OpenRouter",
            primaryMetric: QuotaMetric(label: "Remaining", value: .number(7.5), unit: .usd),
            secondaryMetrics: [],
            resetDate: nil,
            fetchedAt: Date(timeIntervalSince1970: 100),
            status: .ok
        ))
        let scheduler = RefreshScheduler(providers: [provider], store: store)

        await scheduler.refreshOnce(now: Date(timeIntervalSince1970: 100))

        XCTAssertEqual(await store.snapshot(for: "openrouter")?.primaryMetric.formattedValue, "$7.50")
    }

    func testMenuBarTitleShowsSingleProviderMetric() async {
        let store = QuotaStore()
        await store.update(ProviderQuotaSnapshot(
            providerID: "openrouter",
            displayName: "OpenRouter",
            primaryMetric: QuotaMetric(label: "Remaining", value: .number(7.5), unit: .usd),
            secondaryMetrics: [],
            resetDate: nil,
            fetchedAt: Date(timeIntervalSince1970: 100),
            status: .ok
        ))

        let title = await store.menuBarTitle(now: Date(timeIntervalSince1970: 120), maxAge: 300)

        XCTAssertEqual(title, "$7.50")
    }
}

private struct StubQuotaProvider: QuotaProvider {
    let snapshot: ProviderQuotaSnapshot
    var providerID: String { snapshot.providerID }

    func fetchQuota(now: Date) async -> ProviderQuotaSnapshot {
        snapshot
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `swift test --filter RefreshSchedulerTests`

Expected: FAIL because `QuotaStore` and `RefreshScheduler` do not exist.

- [ ] **Step 3: Implement actor-based quota store**

Create `Sources/TokenBarCore/Store/QuotaStore.swift`:

```swift
import Foundation

public actor QuotaStore {
    private var snapshotsByProviderID: [String: ProviderQuotaSnapshot] = [:]

    public init() {}

    public func update(_ snapshot: ProviderQuotaSnapshot) {
        snapshotsByProviderID[snapshot.providerID] = snapshot
    }

    public func snapshot(for providerID: String) -> ProviderQuotaSnapshot? {
        snapshotsByProviderID[providerID]
    }

    public func snapshots() -> [ProviderQuotaSnapshot] {
        snapshotsByProviderID.values.sorted { $0.displayName < $1.displayName }
    }

    public func menuBarTitle(now: Date, maxAge: TimeInterval) -> String {
        let values = snapshotsByProviderID.values
        guard !values.isEmpty else { return "TokenBar" }
        if values.count == 1, let snapshot = values.first, snapshot.status == .ok, snapshot.isFresh(now: now, maxAge: maxAge) {
            return snapshot.primaryMetric.formattedValue
        }
        let okCount = values.filter { $0.status == .ok && $0.isFresh(now: now, maxAge: maxAge) }.count
        return "\(okCount)/\(values.count) OK"
    }
}
```

- [ ] **Step 4: Implement refresh scheduler**

Create `Sources/TokenBarCore/Scheduling/RefreshScheduler.swift`:

```swift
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
```

- [ ] **Step 5: Run tests to verify they pass**

Run: `swift test --filter RefreshSchedulerTests`

Expected: PASS with 2 tests.

- [ ] **Step 6: Commit**

```bash
git add Sources/TokenBarCore/Store Sources/TokenBarCore/Scheduling Tests/TokenBarCoreTests/RefreshSchedulerTests.swift
git commit -m "feat: add quota refresh store"
```

---

### Task 7: SwiftUI Menu Bar App

**Files:**
- Create: `Sources/TokenBarApp/TokenBarApp.swift`
- Create: `Sources/TokenBarApp/AppModel.swift`
- Create: `Sources/TokenBarApp/Views/MenuBarLabel.swift`
- Create: `Sources/TokenBarApp/Views/ProviderListView.swift`
- Create: `Sources/TokenBarApp/Views/SettingsView.swift`

**Interfaces:**
- Consumes: `ConfigStore`, `ProviderRegistry`, `KeychainCredentialStore`, `URLSessionHTTPClient`, `QuotaStore`, `RefreshScheduler`.
- Produces: runnable macOS menu bar app executable.

- [ ] **Step 1: Create app model**

Create `Sources/TokenBarApp/AppModel.swift`:

```swift
import Foundation
import TokenBarCore

@MainActor
final class AppModel: ObservableObject {
    @Published var menuBarTitle: String = "TokenBar"
    @Published var snapshots: [ProviderQuotaSnapshot] = []
    @Published var configError: String?

    private let store = QuotaStore()
    private var scheduler: RefreshScheduler?
    private var refreshInterval: TimeInterval = 300

    func start() {
        let configResult = ConfigStore().load()
        switch configResult {
        case let .failure(error):
            configError = String(describing: error)
            return
        case let .success(config):
            refreshInterval = config.display.refreshIntervalSeconds
            let registry = ProviderRegistry(
                credentialStore: KeychainCredentialStore(),
                httpClient: URLSessionHTTPClient()
            )
            let providers = config.enabledProviders.compactMap { try? registry.makeProvider(for: $0) }
            scheduler = RefreshScheduler(providers: providers, store: store)
            scheduler?.start(interval: refreshInterval)
            Task { await refreshNow() }
        }
    }

    func refreshNow() async {
        await scheduler?.refreshOnce()
        snapshots = await store.snapshots()
        menuBarTitle = await store.menuBarTitle(now: Date(), maxAge: refreshInterval * 2)
    }
}
```

- [ ] **Step 2: Create app entry point**

Create `Sources/TokenBarApp/TokenBarApp.swift`:

```swift
import SwiftUI

@main
struct TokenBarApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra(model.menuBarTitle, systemImage: "chart.bar.xaxis") {
            ProviderListView(model: model)
                .task {
                    model.start()
                }
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView()
        }
    }
}
```

- [ ] **Step 3: Create dropdown view**

Create `Sources/TokenBarApp/Views/ProviderListView.swift`:

```swift
import SwiftUI
import AppKit
import TokenBarCore

struct ProviderListView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let configError = model.configError {
                Text("Config error")
                    .font(.headline)
                Text(configError)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if model.snapshots.isEmpty {
                Text("TokenBar")
                    .font(.headline)
                Text("No quota data loaded")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(model.snapshots, id: \.providerID) { snapshot in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(snapshot.displayName)
                                .font(.headline)
                            Spacer()
                            Text(snapshot.primaryMetric.formattedValue)
                                .font(.body.monospacedDigit())
                        }
                        Text(statusText(snapshot.status))
                            .font(.caption)
                            .foregroundStyle(snapshot.status == .ok ? .secondary : .red)
                    }
                    Divider()
                }
            }

            HStack {
                Button("Refresh") {
                    Task { await model.refreshNow() }
                }
                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
            }
        }
        .padding(16)
        .frame(width: 320)
    }

    private func statusText(_ status: ProviderStatus) -> String {
        switch status {
        case .ok: return "OK"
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
```

- [ ] **Step 4: Create label view and minimal settings view**

Create `Sources/TokenBarApp/Views/MenuBarLabel.swift`:

```swift
import SwiftUI

struct MenuBarLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .monospacedDigit()
    }
}
```

Create `Sources/TokenBarApp/Views/SettingsView.swift`:

```swift
import SwiftUI
import TokenBarCore

struct SettingsView: View {
    var body: some View {
        Form {
            Text("Config file")
            Text(ConfigStore.defaultConfigURL.path)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(width: 520)
    }
}
```

- [ ] **Step 5: Build app**

Run: `swift build`

Expected: PASS and builds `TokenBarApp`.

- [ ] **Step 6: Commit**

```bash
git add Sources/TokenBarApp
git commit -m "feat: add menu bar app"
```

---

### Task 8: End-To-End Verification And Docs

**Files:**
- Create: `README.md`
- Create: `.gitignore`
- Modify: any files required to fix verification failures.

**Interfaces:**
- Consumes: all prior tasks.
- Produces: documented local run path and clean verification.

- [ ] **Step 1: Add `.gitignore`**

Create `.gitignore`:

```gitignore
.build/
.swiftpm/
DerivedData/
*.xcuserdata/
```

- [ ] **Step 2: Add README**

Create `README.md`:

```markdown
# TokenBar

TokenBar is a native macOS menu bar app for showing AI API quota and usage status from official provider APIs.

## Configuration

Create:

```text
~/Library/Application Support/TokenBar/config.yaml
```

Example:

```yaml
display:
  menuBarProvider: aggregate
  refreshIntervalSeconds: 300

providers:
  - id: openrouter-main
    type: openrouter
    name: OpenRouter
    credentialRef: openrouter-main
    enabled: true
```

Credentials are stored in macOS Keychain under the `TokenBar` service.

## Development

Run tests:

```bash
swift test
```

Build:

```bash
swift build
```
```

- [ ] **Step 3: Run full test suite**

Run: `swift test`

Expected: PASS.

- [ ] **Step 4: Build release binary**

Run: `swift build -c release`

Expected: PASS.

- [ ] **Step 5: Check git status**

Run: `git status --short`

Expected: only intentional README/gitignore/fix files are modified.

- [ ] **Step 6: Commit**

```bash
git add README.md .gitignore Sources Tests Package.swift
git commit -m "docs: add tokenbar usage notes"
```

---

## Self-Review

- Spec coverage: The plan covers native `MenuBarExtra`, multi-provider adapter structure, YAML config, Keychain, refresh scheduling, normalized metrics, error states, security redaction, and no scraping.
- Scope check: OpenAI and Anthropic official endpoint details are intentionally gated in Task 5 because current official API behavior must be verified immediately before implementation.
- Placeholder scan: There are no `TBD`, `TODO`, `implement later`, or vague standalone instructions. Temporary provider stubs are replaced by concrete adapter implementations in Task 5.
- Type consistency: `ProviderConfig`, `QuotaProvider`, `ProviderQuotaSnapshot`, `QuotaStore`, and `RefreshScheduler` names are consistent across tasks.
