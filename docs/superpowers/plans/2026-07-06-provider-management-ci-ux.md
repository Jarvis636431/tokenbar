# Provider Management CI UX Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add CI, provider management in Settings, and configurable menu bar display.

**Architecture:** Keep YAML as persistence and add deterministic writing in `ConfigStore`. Let `AppModel` own config reload/save and pass itself into `SettingsView`. Settings edits a draft provider list, writes config, then reloads the running app.

**Tech Stack:** SwiftUI, Swift Package Manager, GitHub Actions macOS runner, existing hand-rolled YAML subset.

## Global Constraints

- API keys stay in Keychain, never in YAML.
- Settings can manage `openai`, `anthropic`, `openrouter`, and `generic-http`.
- YAML remains user-editable and is written in a stable format the current parser can read.
- Menu bar can show aggregate status or a selected provider.
- CI runs `swift build`, `swift build -c release`, and `swift test`.

---

### Task 1: Config Persistence

- [ ] Add `ConfigStore.save(_:to:)`, `ConfigStore.render(_:)`, and `ConfigStore.exampleConfig()`.
- [ ] Add config writer tests for round-trip and selected `menuBarProvider`.
- [ ] Build.
- [ ] Commit.

### Task 2: AppModel Reload And Menu Display

- [ ] Add published `config`, `configErrors`, and config save/reload methods.
- [ ] Add `QuotaStore.clear()`.
- [ ] Update menu title selection to respect `display.menuBarProvider`.
- [ ] Build.
- [ ] Commit.

### Task 3: Settings Provider Management UX

- [ ] Pass `AppModel` into `SettingsView`.
- [ ] Replace credential-only settings with display picker, provider list, provider editor, credential save, and config save.
- [ ] Support add/delete/enable/edit for four provider types.
- [ ] Build.
- [ ] Commit.

### Task 4: CI And Docs

- [ ] Add `.github/workflows/ci.yml`.
- [ ] Update README for UI provider management and CI.
- [ ] Run `swift build`, `swift build -c release`, and `swift test`.
- [ ] Commit.
