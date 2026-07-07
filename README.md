# TokenBar

TokenBar is a native macOS menu bar app for showing AI API quota, spend, and usage signals from official provider APIs.

It is designed to run as a menu bar utility. Packaged builds set `LSUIElement=true`, so TokenBar appears in the menu bar without a Dock icon or Cmd+Tab entry.

## Current Status

TokenBar currently supports:

- Provider management from the Settings window.
- Non-secret configuration persisted to YAML.
- Automatic example config creation on first launch.
- API keys stored in macOS Keychain.
- Menu bar display selection: aggregate status or one provider.
- Config reload from the menu bar.
- Open/reveal config file actions from Settings.
- Launch at Login toggle for packaged app builds.
- Built-in providers: OpenAI, Anthropic, OpenRouter, and Generic HTTP.
- Local `.app` bundle generation with `scripts/build-app.sh`.

## Quick Start

For development:

```bash
swift run TokenBarApp
```

For day-to-day local use, build the app bundle:

```bash
scripts/build-app.sh
open dist/TokenBar.app
```

The generated app is:

```text
dist/TokenBar.app
```

You can drag this app into `/Applications` if you want to keep it around. Re-run `scripts/build-app.sh` after code changes.

## Settings

Open TokenBar from the menu bar and choose `Settings`.

In Settings you can:

- Add, edit, enable, or delete providers.
- Choose the menu bar display: aggregate status or a specific provider.
- Save provider configuration to YAML.
- Save API keys to Keychain using a provider's `credentialRef`.
- Open the config file or reveal it in Finder.
- Create an example config file.
- Toggle Launch at Login.
- Reload the running app after configuration changes.

API keys are never written to YAML.

If the config file does not exist, TokenBar creates an example config on first launch.

## Configuration File

TokenBar stores non-secret settings in:

```text
~/Library/Application Support/TokenBar/config.yaml
```

The Settings UI is the recommended way to edit this file, but it remains user-editable.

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

Supported provider types:

- `openai`
- `anthropic`
- `openrouter`
- `generic-http`

For `generic-http`, `endpoint`, `valuePath`, and `unit` are required. The endpoint must use HTTPS.

## Credentials

Credentials are stored in macOS Keychain under the `TokenBar` service.

The easiest path is to use Settings:

1. Select or add a provider.
2. Confirm its `credentialRef`.
3. Paste the API key.
4. Choose `Save key`.

You can also write credentials from Terminal:

```bash
security add-generic-password \
  -s TokenBar \
  -a openrouter-main \
  -w "your-api-key" \
  -U
```

The `-a` account value must match the provider's `credentialRef`.

## Launch at Login

Settings includes a `Launch at login` toggle backed by `ServiceManagement.SMAppService.mainApp`.

This is intended for packaged app usage:

```bash
scripts/build-app.sh
open dist/TokenBar.app
```

Apple requires apps using `SMAppService` to be properly signed. Unsigned local builds or `swift run TokenBarApp` may fail to register as a login item; TokenBar shows the returned system error in Settings.

## Provider Metrics

TokenBar labels each provider with the closest reliable metric exposed by that provider's official API.

- OpenRouter: remaining credit from `GET https://openrouter.ai/api/v1/credits`.
- OpenAI: spend over the last 30 days from `GET https://api.openai.com/v1/organization/costs`.
- Anthropic: message token usage over the last 30 days from `GET https://api.anthropic.com/v1/organizations/usage_report/messages`.
- Generic HTTP: one configured JSON value from a HTTPS endpoint with bearer-token authentication.

OpenAI and Anthropic do not currently show a fake "remaining token" value. They show the official cost/usage metric instead.

## App Bundle

Build:

```bash
scripts/build-app.sh
```

Verify:

```bash
scripts/verify-app-bundle.sh
```

The bundle script:

- Runs `swift build -c release`.
- Creates `dist/TokenBar.app`.
- Copies `Resources/Info.plist`.
- Copies the release executable into `Contents/MacOS/TokenBarApp`.
- Optionally signs the app when `CODESIGN_IDENTITY` is set.

Example signing:

```bash
CODESIGN_IDENTITY="Developer ID Application: Example" scripts/build-app.sh
```

This project does not yet include notarization.

## Development

Build debug:

```bash
swift build
```

Build release:

```bash
swift build -c release
```

Run tests:

```bash
swift test
```

On this local machine, `swift test` may fail with `no such module 'XCTest'` when only Command Line Tools are installed or the active toolchain is incomplete. A full Xcode toolchain should provide XCTest.

To switch to full Xcode when installed:

```bash
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
swift test
```

## CI

GitHub Actions runs on macOS and verifies:

```bash
swift build
swift build -c release
scripts/build-app.sh
scripts/verify-app-bundle.sh
swift test
```

Workflow file:

```text
.github/workflows/ci.yml
```

## Project Layout

```text
Sources/TokenBarApp/      macOS SwiftUI app and Settings UI
Sources/TokenBarCore/     config, providers, credentials, networking, scheduling
Resources/Info.plist      app bundle metadata
scripts/build-app.sh      local app bundle builder
scripts/verify-app-bundle.sh
Tests/TokenBarCoreTests/  unit tests
```

## Known Gaps

- No app icon yet.
- No notarization pipeline yet.
- YAML parsing/writing uses a narrow project-specific subset, not a general YAML library.
- Local tests require a working XCTest toolchain.
