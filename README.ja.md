# TokenPilot

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-macOS%2015+-lightgrey.svg)](https://github.com/eowlsdh/TokenPilot)
[![Swift](https://img.shields.io/badge/Swift-6.0-orange.svg)](https://swift.org)

> **ブラウザ Cookie 不要・純粋 Swift 製。12 の AI コーディングエージェントを一目で把握する macOS メニューバー＆CLI モニター。**  
> サードパーティ依存ゼロの単一バイナリで、残りクォータ、消費ペース、コスト予測、端末の `statusline` までまとめて提供します。
>
> TokenPilot は OpenAI、Anthropic、Google、DeepSeek、xAI、opencode、AWS/Kiro と提携しておらず、公式認証製品でもありません。

**動作要件: macOS 15.0 以降**（macOS 26+ ではネイティブ Liquid Glass に対応）。

[English](README.md) · [한국어](README.ko.md) · [简体中文](README.zh-CN.md)

![TokenPilot ダーク/ライト概要画面および 7 日間履歴画面](docs/assets/readme-screenshot.png)

---

## インストール

```bash
brew install --cask eowlsdh/tap/tokenpilot
```

`TokenPilot.app` と同梱 CLI（`tokenpilot summary`、`tokenpilot statusline`、`tokenpilot blocks --watch`）が同時に利用可能になります。  
ソースからビルドする場合は `make bundle && open build/TokenPilot.app` を実行してください（`build/TokenPilot.zip` も生成されます）。

---

## TokenPilot が選ばれる理由

| 機能 | TokenPilot | CodexBar | ccusage |
|---|---|---|---|
| **Zero-cookie / アカウント不要の既定動作** | ✅ ローカルメタデータ＋任意 API | Cookie 連携オプション | ✅ ローカル JSONL |
| **ネイティブ macOS メニューバー＋ベント UI** | ✅ 純粋 Swift / SwiftUI | ✅ Swift メニューバー | ❌ CLI のみ |
| **フローティング HUD (`⌘⇧M`) ＋ `⌘K` パレット** | ✅ 内蔵 | ポップオーバー中心 | ❌ CLI のみ |
| **内蔵 CLI (`statusline` / `blocks --watch`)** | ✅ 単一バイナリに統合 | 別 CLI | ✅ CLI ツール |
| **12 種類の AI エージェント対応** | ✅ Claude, Codex, Antigravity, opencode, Kiro, Command Code, Grok, JetBrains, DeepSeek, MiniMax, Z.ai, OpenRouter | 主要エージェント | Claude Code / Codex |
| **5 言語対応 ＋ シェアカード出力** | ✅ EN / KO / JA / ZH-Hans / ZH-Hant | EN | EN |

---

## 主な画面と CLI

- **Menu bar**: 選択した AI ごとの残りパーセントを 2 段の `NSStatusItem`（個別項目 / 統合項目）で表示。
- **Overview**: ヒーローカード（残量・リセットカウントダウン・消費ペース）＋ クリックでフォーカス切替できる 2 列プロバイダベントグリッド＋クイックドック（`ミニ HUD` / `共有カード` / `要約コピー`）。
- **History**: 7 日/月次/時間帯/5 時間ブロック推移、12 週間ヒートマップ、月末支出・キャッシュ節約予測、JSON/CSV 書き出し、X / Threads 用 PNG シェアカード。
- **CLI**: `tokenpilot summary`、`tokenpilot statusline`、`tokenpilot blocks --watch`、`tokenpilot export --format json|csv`。

---

## Provider 対応とプライバシー境界

TokenPilot は **使用量メタデータ** のみを扱い、プロンプト本文・レスポンス本文・ブラウザ Cookie・任意の Keychain 項目は読みません。Provider auth 素材は既定では収集せず、唯一の例外は既定 OFF の EXPERIMENTAL/UNOFFICIAL Grok OAuth 週間機能です。

- **Claude Code**: Statusline JSON とローカル JSONL fallback。
- **Codex**: 明示的 ON の Limit Hints Connector、手動 `/status` 推定、ローカル JSONL。
- **Antigravity CLI / 従来の Gemini telemetry**: `~/Library/Application Support/TokenPilot/antigravity-statusline.json` ブリッジと `~/.gemini/telemetry.log` に対応。
- **DeepSeek / MiniMax / Z.ai / OpenRouter**: Keychain 保存 API key による公式エンドポイント取得（DeepSeek は `/user/balance` の `topped_up_balance` を native currency で表示）。
- **Grok / xAI**: ローカル context 経路は `~/.grok/sessions/**/signals.json` の数値メタデータ（`100 - contextWindowUsage`）のみを読み、`auth.json` / OAuth token は読みません。別途、既定 OFF の EXPERIMENTAL OAuth 週間機能のみ明示的同意後に固定 `~/.grok/auth.json` をメモリ専用リクエストに利用します。
- **opencode / Kiro / Command Code / JetBrains**: ローカルセッション DB（読み取り専用）・クレジット・IDE キャッシュに対応。

## Build / Test

```bash
make build-strict
make test
make bundle
```
