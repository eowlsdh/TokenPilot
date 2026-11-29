# TokenPilot

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-macOS%2015+-lightgrey.svg)](https://github.com/eowlsdh/TokenPilot)
[![Swift](https://img.shields.io/badge/Swift-6.0-orange.svg)](https://swift.org)
[![Localization](https://img.shields.io/badge/Locales-EN%2FKO%2FJA%2FZH--Hans%2FZH--Hant-blueviolet.svg)](#localization)

> **Zero-cookie, pure-Swift macOS menu bar & CLI monitor for 12 AI coding agents.**  
> Track live remaining quotas, burn rate, spend forecasts, and terminal statuslines in one native binary — without scraping browser cookies, shipping Electron, or collecting prompts.
>
> TokenPilot is not affiliated with OpenAI, Anthropic, Google, DeepSeek, xAI, opencode, or AWS/Kiro.

**Requires macOS 15.0 or later.** Native Liquid Glass is used on macOS 26+. Earlier macOS versions are not supported.

[한국어 README](README.ko.md) · [日本語 README](README.ja.md) · [简体中文 README](README.zh-CN.md)

![TokenPilot dark overview, light overview, and 7-day History views](docs/assets/readme-screenshot.png)

---

## Install in 10 Seconds

### Homebrew (Recommended)

```bash
brew install --cask eowlsdh/tap/tokenpilot
```

This installs both **`TokenPilot.app`** and the bundled **`tokenpilot`** CLI (`tokenpilot summary`, `tokenpilot statusline`, `tokenpilot blocks --watch`).

> **Ad-hoc build note:** until the notarized build ships, Homebrew marks the app as quarantined. If `tokenpilot` hangs or opens the app instead of printing output, verify the SHA-256 and clear the attribute:
>
> ```bash
> xattr -dr com.apple.quarantine "/Applications/TokenPilot.app"
> ```
>
> A notarized release will not need this.

### GitHub Releases / Source

- **Release ZIP**: Download `TokenPilot.zip` from [GitHub Releases](https://github.com/eowlsdh/TokenPilot/releases), unzip, and open `TokenPilot.app`. (If macOS Gatekeeper prompts on an ad-hoc signed build, right-click the app and choose **Open**.)
- **Build from Source**:
  ```bash
  git clone https://github.com/eowlsdh/TokenPilot.git
  cd TokenPilot
  make bundle
  open build/TokenPilot.app
  ```
- **Xcode**:
  ```bash
  xcodegen generate && open TokenPilot.xcodeproj
  ```

---

## Why TokenPilot?

AI coding assistants hide quotas in different places. TokenPilot brings them into a native macOS menu bar strip (`CODEX 77% · CLAUDE 42%`), an at-a-glance Bento popover, an always-on-top Floating HUD (`⌘⇧M`), a `⌘K` command palette, and a terminal CLI — **with zero third-party packages and zero browser-cookie scraping**.

### Scope, not a scoreboard

TokenPilot is deliberately narrower than an all-provider dashboard:

- **Local-first by construction.** By default it reads only usage metadata the tools already write, plus official APIs you explicitly enable. It never reads browser cookies and never extracts, stores, displays, logs, or exports prompt or response text; the separate default-off experimental OAuth probes can read a provider credential file only after explicit consent.
- **Honest labels.** Provider-reported quota, local activity, manual values, and estimates are shown as different things. Local activity is never presented as official remaining quota.
- **Tested surface over raw provider count.** The 12 adapters here are covered end to end by the test suite. CodexBar covers 100+ providers and macOS 14+; ccusage and codeburn are mature cross-platform CLIs. If breadth or Windows/Linux is your priority, use them.

TokenPilot's niche is the combination they do not offer: a native, zero-cookie macOS menu bar app and a read-only CLI in one binary, with an explicit privacy boundary.

---

## App Surfaces & Signature Workflows

| Surface | What it gives you |
|---|---|
| **Menu bar** | Two-row `NSStatusItem` provider/percentage blocks — keep providers as **Separate items** or combine into one **Combined item**, with configurable width (`Full` / `Standard` / `Narrow`) and mini trend bar. |
| **Overview** | Accent-edged Hero card (primary quota, countdown timer, burn rate, exhaustion estimate), interactive 2-column Provider Bento Grid (`1-click` Hero focus), live local-activity tiles, and quick actions (`Mini HUD`, `Share Card`, `Copy summary`). |
| **Floating HUD (`⌘⇧M`)** | Compact always-on-top telemetry pill that floats cleanly beside your editor or terminal. |
| **Command Palette (`⌘K`)** | Keyboard-first launcher to switch providers/screens, toggle HUD/pin, export, or jump to diagnostics. |
| **History & Share Card** | 7-day bar chart, monthly/hourly/5h-block trends, spend & cache-savings forecast, 12-week heatmap, model/project breakdown, JSON/CSV export, and redacted PNG **Share Cards** (`Dark` / `Aurora` / `Light`) for X & Threads. |
| **Settings** | Quick-jump navigation (`Sources`, `Alerts`, `General`, `Privacy`), Provider Diagnostics, Codex Limit Hints Connector, DeepSeek balance/API key setup, Grok local context diagnostics, Telegram/Discord alerts, 5 languages, and explicit privacy boundaries. |

---

## CLI Usage (`tokenpilot` / `TokenMonitor`)

The app binary doubles as a read-only CLI for terminal statuslines, scripts, and exports:

```bash
# Today's local usage totals
tokenpilot summary

# Compact editor/terminal statusline (ccusage-style)
tokenpilot statusline
tokenpilot statusline --components capacity,block,burn --provider claude --no-color

# Rolling 5-hour blocks with live watch mode
tokenpilot blocks --recent --watch

# Period totals, reports (md/csv/json/svg), and history audit
tokenpilot stats --period last7Days
tokenpilot report --md
tokenpilot audit

# Privacy-redacted export
tokenpilot export --period last7Days --capacity
tokenpilot export --format csv --period today --out usage.csv
```

> Paths, project labels, session IDs, prompts, responses, and credentials are never emitted by `statusline` or `export`. Stale evidence beyond its freshness window is explicitly flagged `·S` rather than presented as current.

---

## Supported Providers & Trust Boundaries

TokenPilot reads **usage metadata** from local files and explicitly configured sources. It does **not** read browser cookies, and it never extracts, stores, displays, logs, or exports prompt or response text. Provider auth material is not collected by default; the only exception is the separate default-off EXPERIMENTAL/UNOFFICIAL Grok OAuth weekly feature described below.

| Provider | Data Source | Trust Level |
|---|---|---|
| **Claude Code** | Statusline JSON + local project JSONL fallback | High when statusline/rate-limit fields are present. |
| **Codex** | Opt-in Codex CLI limit hints, manual `/status` / manual estimates, local activity JSONL | Medium/estimated/unofficial unless Codex exposes stable official quota metadata. |
| **Antigravity CLI** | TokenPilot statusLine JSON bridge at `~/Library/Application Support/TokenPilot/antigravity-statusline.json`; legacy Gemini `~/.gemini/telemetry.log` supported | High for Antigravity statusLine and Gemini telemetry metadata. |
| **opencode** | Read-only SQLite `~/.local/share/opencode/opencode.db` (or `opencode-next.db`) + rate limits | High for token counts & cost; local activity is never conflated with quota. |
| **DeepSeek** | Optional API-key request to official `/user/balance` (`topped_up_balance`), plus manual fallback | High for official balance responses; manual values are clearly labeled. |
| **Kiro** | Read-only IDE `usage_summary` credits (`~/.kiro/sessions/`) + CLI context % | High for Kiro-reported credits (shown as credits, never guessed as tokens). |
| **Command Code** | Read-only local transcripts (`~/.commandcode/projects/`), never reads `auth.json` | High for recorded local spend/tokens. |
| **JetBrains AI Assistant** | IDE cache `options/AIAssistantQuotaManager2.xml` (folder permission required in sandbox) | High for IDE-cached quota. |
| **Grok / xAI** | Numeric local context metadata from `~/.grok/sessions/**/signals.json`; optional default-off EXPERIMENTAL/UNOFFICIAL OAuth weekly usage after explicit consent | Local context shows remaining context (`100 - contextWindowUsage`), not subscription quota. Manual weekly truth has precedence. Experimental OAuth weekly is presentation-only and may break. |
| **MiniMax / Z.ai / OpenRouter** | Official usage endpoints with user-saved Keychain API keys | High when key is saved; disabled with no guessing otherwise. |

### Antigravity CLI setup

The Gemini-facing provider slot defaults to **Antigravity CLI**:

1. Open **Settings → Setup Guide → Connect Antigravity CLI**.
2. Run the generated bridge script once; it registers Antigravity's `statusLine` command.
3. Restart or re-open Antigravity CLI, run any prompt, then verify:
   ```text
   ~/Library/Application Support/TokenPilot/antigravity-statusline.json
   ```

The bridge stores only allowlisted token metadata (model id/name, context totals, current usage, percentage) and **never** stores prompt text, response text, email, cwd/workspace path, or auth material.

### Grok / xAI source

TokenPilot's **local context** path reads only numeric metadata from `~/.grok/sessions/**/signals.json` and never reads `auth.json`, OAuth tokens, prompts, responses, or billing data. Grok's menu-bar value is remaining local context (`100 - contextWindowUsage`), not provider quota.

A **separate** default-off **EXPERIMENTAL / UNOFFICIAL** OAuth weekly feature may, only after explicit consent, read the selected access token and expiry from `~/.grok/auth.json` for one fixed weekly billing request, keep the token memory-only, and never display, log, store, diagnose, or export it.

### Provider diagnostics

First-run setup is centered in **Settings → Provider Diagnostics**, showing per-provider status, confidence, last-checked time, and next action without exposing raw paths, prompts, responses, or secrets.

---

## GitHub Release positioning

TokenPilot is positioned as a **local-first AI coding usage meter for the macOS menu bar**:

- **No cloud dashboard**: usage stays on-device.
- **No account required**: no TokenPilot account or provider login flow.
- **No provider token collection**: secrets (DeepSeek balance / MiniMax / Z.ai / OpenRouter / Telegram / Discord) are stored in TokenPilot's Keychain only when explicitly configured and are never shown or exported. Grok local context never reads auth material.
- **Honest confidence labels**: official, local, manual, estimated, experimental, and limit-hint sources are visibly distinct.
- **Release artifacts**: `make bundle` produces `build/TokenPilot.app` and `build/TokenPilot.zip`.

Release copy must stay evidence-bound: do not claim notarization, App Store availability, provider account validation, or exact provider billing/quota authority unless those checks were actually performed.

---

## Privacy

| ✅ Reads | ❌ Never extracts / stores / displays / exports |
|----------|------------------------------|
| Claude statusline JSON | Browser cookies |
| Antigravity statusLine JSON bridge / Gemini `telemetry.log` | Raw prompt or response text |
| User-entered Codex / DeepSeek values | Exported secrets or webhooks |
| User-saved Keychain API keys (`TokenPilot` item) | Other apps' Keychain items |
| Grok numeric local context (`~/.grok/sessions/**/signals.json`) | Grok prompts/responses or `auth.json` on local-context path |
| Read-only local DBs (`opencode.db`, Kiro sessions) | Persisted Grok OAuth tokens (experimental path is memory-only after consent) |

See [docs/PRIVACY.md](docs/PRIVACY.md) and [SECURITY.md](SECURITY.md) for full details.

---

## Architecture & Verification

```text
Sources/
├── TokenApp/      # SwiftUI views (Bento Overview, History charts, Settings, Floating HUD, ⌘K Palette, Share Card)
└── TokenCore/     # Adapters, aggregation, forecasts, Keychain, CLI, redaction, 5-locale localization
Tests/             # Unit, integration, UI-contract, contrast, Liquid Glass, and security-posture suites
Packaging/         # Homebrew Cask template & release automation scripts
```

```bash
make build-strict   # swift build --build-system native -Xswiftc -warnings-as-errors
make test           # swift test --build-system native
make verify         # strict build + tests + release app bundle smoke
```

## Localization

| Language | Status |
|---|---|
| English | ✅ Full |
| 한국어 | ✅ Full |
| 日本語 | ✅ Supported |
| 简体中文 | ✅ Supported |
| 繁體中文 | ✅ Supported |

## Contributing & License

Contributions are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md) and run `make verify` before opening a PR.  
MIT License — see [LICENSE](LICENSE).
