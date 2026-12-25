# TokenPilot

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-macOS%2015+-lightgrey.svg)](https://github.com/eowlsdh/TokenPilot)
[![Swift](https://img.shields.io/badge/Swift-6.0-orange.svg)](https://swift.org)
[![Localization](https://img.shields.io/badge/Locales-EN%2FKO%2FJA%2FZH--Hans%2FZH--Hant-blueviolet.svg)](#localization)

> **Zero-cookie, pure-Swift macOS menu bar & CLI monitor for 12 AI coding agents.**  
> Track live remaining quotas, burn rate, spend forecasts, and terminal statuslines in one native binary — without scraping browser cookies, shipping Electron, or collecting prompts.
>
> TokenPilot is not affiliated with OpenAI, Anthropic, Google, DeepSeek, xAI, opencode, or AWS/Kiro. The TokenPilot name and logo belong to this project; the MIT licence does not grant permission to use the name.

**Requires macOS 15.0 or later.** Earlier macOS versions are not supported.

[한국어 README](README.ko.md) · [日本語 README](README.ja.md) · [简体中文 README](README.zh-CN.md)

![TokenPilot's Ledger board in dark and light, and the Providers page of the Inspector, with sample data](docs/assets/readme-screenshot.png)

<sub>Sample data, not a real account.</sub>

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

- **Release ZIP**: Download `TokenPilot.zip` from [GitHub Releases](https://github.com/eowlsdh/TokenPilot/releases), unzip, and open `TokenPilot.app`. (The ad-hoc signed build is not notarized, so macOS blocks the first launch. Open it once, then go to **System Settings → Privacy & Security**, scroll down, and click **Open Anyway**.)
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

### First run

1. Click the menu bar item. Claude Code, Codex, Antigravity, opencode, Kiro and DeepSeek are switched on by default. They are read from the files those tools already keep on your Mac, with two exceptions: DeepSeek needs an API key, and Antigravity needs a [one-time setup](#antigravity-cli-setup).
2. If something is missing, open **Settings → Providers** in the popover: switch the provider on, choose its folder, or save an API key (DeepSeek, MiniMax, Z.ai, OpenRouter).
3. To look around without any data, turn on **Privacy → Preview sample data when no source is connected**. Sample values are marked `MOCK`.

---

## Why TokenPilot?

AI coding assistants hide quotas in different places. TokenPilot brings them into a native macOS menu bar strip (`CODEX 77% · CLAUDE 42%`), a one-column popover that puts the tightest limit first, an Inspector window for usage and settings, an always-on-top Floating HUD, and a terminal CLI — **with zero third-party packages and zero browser-cookie scraping**.

### Scope, not a scoreboard

TokenPilot is deliberately narrower than an all-provider dashboard:

- **Local-first by construction.** By default it reads only usage metadata the tools already write, plus official APIs you explicitly enable. It never reads browser cookies and never extracts, stores, displays, logs, or exports prompt or response text; the default-off [usage lookups](docs/PRIVACY.md#opt-in-usage-lookups) can read a token or key that a provider's own tool saved, only after explicit consent.
- **Honest labels.** Provider-reported quota, local activity, manual values, and estimates are shown as different things. Local activity is never presented as official remaining quota.
- **Tested surface over raw provider count.** The 12 adapters here are covered end to end by the test suite. CodexBar covers 100+ providers and macOS 14+; ccusage and codeburn are mature cross-platform CLIs. If breadth or Windows/Linux is your priority, use them.

TokenPilot's niche is the combination they do not offer: a native, zero-cookie macOS menu bar app and a CLI in one binary, with an explicit privacy boundary.

---

## App Surfaces & Signature Workflows

| Surface | What it gives you |
|---|---|
| **Menu bar** | Provider and percentage in two rows. Choose the display (`Detailed` / `Compact` / `Provider metrics` / `Icon only`), one combined item or separate items, the width (`Full` / `Standard` / `Narrow`), and a trend (`Sparkline` / `Bar` / `Off`). |
| **Popover — Ledger board** | One column, no tabs. The tightest limit on top (percentage left, reset, how much of the window has passed, and an estimate of whether it lasts), then one row per provider with its two tightest windows side by side, and today's tokens and cost. Click a row for its other windows, the source label, today's tokens and the limit history. |
| **Inspector window** | Usage (period, models, providers), Providers (on/off, source folders, API keys, connection check), Alerts (channels, thresholds), Menu Bar (style, grouping, width, trend, shortcut), General, Privacy. |
| **Floating HUD** | A small always-on-top panel. Right-click the menu bar item → **Show Floating HUD**. |
| **Advanced windows** | `Inspector → General → Advanced` opens the full settings and the history window: budget, statusline installer, experimental options, export, heatmap and share card. |

---

## CLI Usage (`tokenpilot` / `TokenMonitor`)

The app binary doubles as a CLI for terminal statuslines, scripts, and exports. It is read-only, except for `capture`, which [saves Claude Code's limits](#claude-code-limits):

```bash
# Today's local usage totals
tokenpilot summary

# Compact editor/terminal statusline (ccusage-style)
tokenpilot statusline
tokenpilot statusline --components capacity,block,burn --provider claude --no-color

# Current limit windows (used, remaining, reset), refreshed live
tokenpilot blocks --recent --watch

# Activity statistics, a shareable report (md/csv/json/svg), and gaps in the local history
tokenpilot stats --period last7Days
tokenpilot report --md
tokenpilot audit

# Privacy-redacted export
tokenpilot export --period last7Days --capacity
tokenpilot export --format csv --period today --out usage.csv
```

> Paths, project labels, session IDs, prompts, responses, and credentials are never emitted by `statusline` or `export`. The one exception is `export --instances`, which groups by project and so prints project folder names. Stale evidence beyond its freshness window is explicitly flagged `·S` rather than presented as current.

---

## Supported Providers & Trust Boundaries

TokenPilot reads **usage metadata** from local files and explicitly configured sources. It does **not** read browser cookies, and it never extracts, stores, displays, logs, or exports prompt or response text. Provider auth material is not read by default. The exceptions are the opt-in usage lookups for Claude, Codex, Grok, OpenCode Go and Kiro: each is off until you give explicit consent, sends the token or key that provider's own tool saved only to that provider, and keeps it in memory. What each one reads is listed in [docs/PRIVACY.md](docs/PRIVACY.md#opt-in-usage-lookups).

| Provider | Data Source | Trust Level |
|---|---|---|
| **Claude Code** | Statusline JSON + local project JSONL fallback; opt-in usage lookup (EXPERIMENTAL/UNOFFICIAL) | High when statusline/rate-limit fields are present. |
| **Codex** | Opt-in Codex CLI limit hints, opt-in usage lookup (EXPERIMENTAL/UNOFFICIAL), manual `/status` / manual estimates, local activity JSONL | Medium/estimated/unofficial unless Codex exposes stable official quota metadata. |
| **Antigravity CLI** | TokenPilot statusLine JSON bridge at `~/Library/Application Support/TokenPilot/antigravity-statusline.json`; legacy Gemini `~/.gemini/telemetry.log` supported | High for Antigravity statusLine and Gemini telemetry metadata. |
| **opencode** | Read-only SQLite `~/.local/share/opencode/opencode.db` (or `opencode-next.db`); opt-in OpenCode Go usage lookup | High for token counts & cost; local activity is never conflated with quota. |
| **DeepSeek** | Optional API-key request to official `/user/balance` (`topped_up_balance`), plus manual fallback | High for official balance responses; manual values are clearly labeled. |
| **Kiro** | Read-only IDE `usage_summary` credits (`~/.kiro/sessions/`) + CLI context %; opt-in usage-limits lookup | High for Kiro-reported credits (shown as credits, never guessed as tokens). |
| **Command Code** | Read-only local transcripts (`~/.commandcode/projects/`), never reads `auth.json` | High for recorded local spend/tokens. |
| **JetBrains AI Assistant** | IDE cache `options/AIAssistantQuotaManager2.xml` (folder permission required in sandbox) | High for IDE-cached quota. |
| **Grok / xAI** | Numeric local context metadata from `~/.grok/sessions/**/signals.json`; optional default-off EXPERIMENTAL/UNOFFICIAL OAuth weekly usage after explicit consent | Local context shows remaining context (`100 - contextWindowUsage`), not subscription quota. Manual weekly truth has precedence. Experimental OAuth weekly is presentation-only and may break. |
| **MiniMax / Z.ai / OpenRouter** | Official usage endpoints with user-saved Keychain API keys | High when key is saved; disabled with no guessing otherwise. |

### Claude Code limits

Claude Code gives its 5-hour and weekly limits to its status line command and nowhere else:

1. Open **Inspector → Providers** and press **Copy connect command** under Claude Code.
2. Paste it into Terminal once. If you use `CLAUDE_CONFIG_DIR`, run it in a shell where that is set.
3. The row changes to "connected" after the next Claude Code response. Limits come with subscription accounts only.

The command backs up `settings.json`, then changes only `statusLine`: TokenPilot's `capture` gets a copy of the status line JSON, and a status line you already had keeps running. `capture` saves the limits, token counts, model name and session cost, and drops the rest, including paths and the session ID. **Copy disconnect command** in the same row puts the previous status line back. The command uses `jq`; if your Mac does not have it, it says so and changes nothing.

### Antigravity CLI setup

The Gemini-facing provider slot defaults to **Antigravity CLI**:

1. Open **Inspector → General → Open advanced settings**, then **Settings → Setup Guide → Connect Antigravity CLI**.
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

**Inspector → Providers** turns providers on and off, picks their folders, and checks the connection. The full settings window has the details in **Settings → Provider Diagnostics**: per-provider status, confidence, last-checked time, and next action, without exposing raw paths, prompts, responses, or secrets.

---

## GitHub Release positioning

TokenPilot is positioned as a **local-first AI coding usage meter for the macOS menu bar**:

- **No cloud dashboard**: usage stays on-device.
- **No account required**: no TokenPilot account or provider login flow.
- **No provider token collection**: secrets (DeepSeek balance / MiniMax / Z.ai / OpenRouter / Telegram / Discord) are stored in TokenPilot's Keychain only when explicitly configured and are never shown or exported. Opt-in usage lookups hold a tool's saved token in memory only. Grok local context never reads auth material.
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
| Read-only local DBs (`opencode.db`, Kiro sessions) | Persisted OAuth tokens |
| After explicit consent only: the token or key a tool saved, for the [opt-in usage lookups](docs/PRIVACY.md#opt-in-usage-lookups) | That token or key: it stays in memory and goes only to its own provider |

See [docs/PRIVACY.md](docs/PRIVACY.md) and [SECURITY.md](SECURITY.md) for full details.

---

## Architecture & Verification

```text
Sources/
├── TokenApp/      # SwiftUI app (Ledger board and Inspector, advanced settings and history windows, Floating HUD)
└── TokenCore/     # Adapters, aggregation, forecasts, Keychain, CLI, redaction, 5-locale localization
Tests/             # Unit, integration, UI-contract, contrast, Liquid Glass, and security-posture suites
Packaging/         # Homebrew Cask template
Scripts/           # Icon, README and App Store image generators, cask renderer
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

Japanese and Chinese are machine-translated and have not been reviewed by a native speaker. Corrections are welcome.

## Contributing & License

Contributions are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md) and run `make verify` before opening a PR.  
MIT License — see [LICENSE](LICENSE).
