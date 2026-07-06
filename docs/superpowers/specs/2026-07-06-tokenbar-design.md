# TokenBar Design

Date: 2026-07-06

## Goal

TokenBar is a native macOS menu bar utility that shows AI API quota and usage status without opening each provider's website.

The first version should support multiple official API providers through a shared provider interface. It should not scrape websites or depend on browser login state.

## Product Scope

The app provides:

- A compact menu bar label that summarizes the most important quota signal.
- A dropdown menu with per-provider details.
- Periodic background refresh.
- Manual refresh.
- Local configuration for enabled providers.
- Secure credential storage in macOS Keychain.
- Clear error states for authentication failures, network errors, rate limits, and unsupported metrics.

The first version does not provide:

- Website scraping.
- Team administration workflows.
- Historical analytics charts.
- Cloud sync.
- Automatic provider discovery.

## Architecture

The app will be a native SwiftUI macOS app using `MenuBarExtra`.

Core modules:

- `AppShell`: Owns the `MenuBarExtra`, app lifecycle, settings window, and quit command.
- `ProviderRegistry`: Maps configured provider `type` values to provider adapters.
- `QuotaProvider`: A protocol implemented by each provider adapter.
- `RefreshScheduler`: Runs periodic refreshes and manual refreshes.
- `QuotaStore`: Holds the latest provider snapshots and exposes state to SwiftUI views.
- `ConfigStore`: Loads and validates the local configuration file.
- `CredentialStore`: Reads and writes API secrets using macOS Keychain.
- `HTTPClient`: Wraps URL requests, timeouts, JSON decoding, and provider-safe error mapping.

Provider adapters isolate provider-specific behavior from the UI. Adding a platform should require a new adapter and registry entry, not changes to menu rendering or refresh scheduling.

## Provider Interface

Each provider adapter returns a normalized snapshot:

```swift
struct ProviderQuotaSnapshot {
    let providerID: String
    let displayName: String
    let primaryMetric: QuotaMetric
    let secondaryMetrics: [QuotaMetric]
    let resetDate: Date?
    let fetchedAt: Date
    let status: ProviderStatus
}
```

`QuotaMetric` supports different quota units because providers do not expose the same concept of "remaining tokens":

- token count
- request count
- credit balance
- currency spend
- percent used
- custom text

The UI must label the unit explicitly. It should not convert every provider into a fake token balance.

## Configuration

The app reads a YAML file from:

```text
~/Library/Application Support/TokenBar/config.yaml
```

Example:

```yaml
display:
  menuBarProvider: aggregate
  refreshIntervalSeconds: 300

providers:
  - id: openai-main
    type: openai
    name: OpenAI Main
    credentialRef: openai-main
    enabled: true

  - id: anthropic-work
    type: anthropic
    name: Anthropic Work
    credentialRef: anthropic-work
    enabled: true

  - id: openrouter-main
    type: openrouter
    name: OpenRouter
    credentialRef: openrouter-main
    enabled: true

  - id: internal-quota
    type: generic-http
    name: Internal Quota
    credentialRef: internal-quota
    enabled: true
    endpoint: https://example.com/api/quota
    valuePath: remaining_tokens
    unit: tokens
```

Provider API keys are never stored in this file. `credentialRef` identifies a Keychain item managed by the app.

## Built-In Providers

The first implementation should include these provider types:

- `openai`
- `anthropic`
- `openrouter`
- `generic-http`

`generic-http` is intentionally narrow. It supports a single JSON endpoint, bearer-token authentication, one configured value path, and one configured unit. More complex official APIs should receive dedicated adapters.

## Data Flow

1. App launches.
2. `ConfigStore` loads and validates `config.yaml`.
3. `CredentialStore` resolves each enabled provider's credential.
4. `ProviderRegistry` builds provider adapters.
5. `RefreshScheduler` triggers an initial refresh.
6. Each adapter calls its official API through `HTTPClient`.
7. Adapters normalize API responses into `ProviderQuotaSnapshot`.
8. `QuotaStore` publishes snapshots to the menu bar and dropdown views.
9. Scheduler repeats refreshes using the configured interval.

Failed refreshes should preserve the last successful snapshot when possible and attach a visible stale/error status.

## Menu Bar Display

The menu bar label should be short enough to fit comfortably:

- If one provider is enabled, show that provider's primary metric.
- If multiple providers are enabled, show an aggregate status such as `3/4 OK` or the lowest remaining percentage when percentages are available.
- If no fresh data is available, show `TokenBar`.
- If there is an active error, show a compact error indicator in the dropdown and keep the menu bar text stable.

The dropdown shows:

- Provider name.
- Primary metric.
- Secondary metrics when available.
- Last updated time.
- Reset date when available.
- Error or stale status when applicable.
- Refresh now.
- Open settings.
- Quit.

## Error Handling

Errors are normalized into:

- `missingCredential`
- `authFailed`
- `rateLimited`
- `networkUnavailable`
- `providerUnavailable`
- `invalidConfig`
- `unsupportedMetric`
- `unknown`

The UI should show concise user-facing messages. Logs may include technical details, but must not include API keys.

## Security

Secrets are stored only in macOS Keychain.

The app must:

- Never log API keys.
- Never write API keys to `config.yaml`.
- Redact authorization headers in debug output.
- Use HTTPS endpoints for built-in providers.
- Reject non-HTTPS `generic-http` endpoints by default.

## Testing

The implementation should include:

- Unit tests for config validation.
- Unit tests for Keychain wrapper behavior using injectable storage where possible.
- Unit tests for provider response decoding using fixture JSON.
- Unit tests for error normalization.
- Scheduler tests using a controllable clock or injected timer.
- UI smoke coverage for empty, loading, success, stale, and error states.

Provider adapters should be testable without live network calls.

## Provider Verification Requirement

Implementation should verify the current official API endpoints and returned usage fields for each built-in provider before coding adapters. If a provider does not expose remaining quota through an official API, its adapter should expose the closest reliable official metric and label it accurately.

The first implementation should prefer a manually editable configuration file plus a simple settings window for credentials. A fuller provider-management UI can be added after the adapter layer is stable.
