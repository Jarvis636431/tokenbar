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

  - id: openai-main
    type: openai
    name: OpenAI
    credentialRef: openai-main
    enabled: true

  - id: anthropic-main
    type: anthropic
    name: Anthropic
    credentialRef: anthropic-main
    enabled: true

  - id: internal-quota
    type: generic-http
    name: Internal Quota
    credentialRef: internal-quota
    enabled: true
    endpoint: https://example.com/api/quota
    valuePath: data.remaining_tokens
    unit: tokens
```

Credentials are stored in macOS Keychain under the `TokenBar` service. Open the app settings and save each API key using the matching `credentialRef`.

## Provider Metrics

- OpenRouter: shows remaining credit from `GET https://openrouter.ai/api/v1/credits`.
- OpenAI: shows spend over the last 30 days from `GET https://api.openai.com/v1/organization/costs`.
- Anthropic: shows message token usage over the last 30 days from `GET https://api.anthropic.com/v1/organizations/usage_report/messages`.
- Generic HTTP: shows one configured JSON value from a HTTPS endpoint with bearer-token authentication.

## Development

Run tests:

```bash
swift test
```

Build:

```bash
swift build
```

Build release:

```bash
swift build -c release
```
