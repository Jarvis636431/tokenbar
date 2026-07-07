# TokenBar

TokenBar is a native macOS menu bar app for showing AI API quota and usage status from official provider APIs.

## Configuration

The recommended path is to manage providers in the TokenBar settings window:

- Add, edit, enable, or delete providers.
- Choose what the menu bar shows: aggregate status or one provider.
- Save API keys to Keychain using the provider's `credentialRef`.
- Save config to reload the running app.

TokenBar persists non-secret settings in:

```text
~/Library/Application Support/TokenBar/config.yaml
```

You can still edit the YAML directly. Example:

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

CI runs on GitHub Actions with:

```bash
swift build
swift build -c release
scripts/build-app.sh
scripts/verify-app-bundle.sh
swift test
```

## Running TokenBar

For development:

```bash
swift run TokenBarApp
```

To build a macOS app bundle:

```bash
scripts/build-app.sh
```

The app is created at:

```text
dist/TokenBar.app
```

You can run it from Finder or Terminal:

```bash
open dist/TokenBar.app
```

`TokenBar.app` sets `LSUIElement=true`, so it appears only in the menu bar and does not show a Dock icon or Cmd+Tab entry.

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
