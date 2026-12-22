# TokenPilot

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-macOS%2015+-lightgrey.svg)](https://github.com/eowlsdh/TokenPilot)
[![Swift](https://img.shields.io/badge/Swift-6.0-orange.svg)](https://swift.org)

> **ブラウザ Cookie 不要・純粋 Swift 製。12 の AI コーディングエージェントを一目で把握する macOS メニューバー＆CLI モニター。**  
> サードパーティ依存ゼロの単一バイナリで、残りクォータ、消費ペース、コスト予測、端末の `statusline` までまとめて提供します。
>
> TokenPilot は OpenAI、Anthropic、Google、DeepSeek、xAI、opencode、AWS/Kiro と提携しておらず、公式認証製品でもありません。

**動作要件: macOS 15.0 以降**。

[English](README.md) · [한국어](README.ko.md) · [简体中文](README.zh-CN.md)

![TokenPilot Ledger ボードのダーク/ライト画面と Inspector のプロバイダーページ、サンプルデータ](docs/assets/readme-screenshot.png)

<sub>実際のアカウントではなくサンプルデータです。アプリの日本語は機械翻訳で、ネイティブによる確認は受けていません。</sub>

> **このページは現在のソースコードを説明しています。** Homebrew と Release ZIP でインストールされる v1.0.0 は、まだタブ付きの以前のポップオーバーです。Ledger ボードと Inspector ウインドウは次のリリースに入ります。今すぐ使うにはソースからビルドしてください（`make bundle && open build/TokenPilot.app`）。

---

## インストール

```bash
brew install --cask eowlsdh/tap/tokenpilot
```

`TokenPilot.app` と同梱 CLI（`tokenpilot summary`、`tokenpilot statusline`、`tokenpilot blocks --watch`）が同時に利用可能になります。  
ソースからビルドする場合は `make bundle && open build/TokenPilot.app` を実行してください（`build/TokenPilot.zip` も生成されます）。

> **ad-hoc ビルドの注意:** notarized ビルドが公開されるまで、Homebrew はアプリに quarantine 属性を付けます。`tokenpilot` が停止したり、出力の代わりにアプリが開いたりする場合は、SHA-256 を確認してから属性を削除してください。
>
> ```bash
> xattr -dr com.apple.quarantine "/Applications/TokenPilot.app"
> ```
>
> notarized リリースでは不要です。

### はじめて起動したら

1. メニューバー項目をクリックします。Claude Code、Codex、Antigravity、opencode、Kiro、DeepSeek は最初からオンです。各ツールがこの Mac にすでに残しているファイルから読み取ります。ただし DeepSeek には API キー、Antigravity には初回の接続設定（**設定 → 一般 → 詳細設定を開く → セットアップガイド**）が必要です。
2. 表示されないものがあれば、ポップオーバーの**設定 → プロバイダー**でオンにするか、記録フォルダを選ぶか、API キー（DeepSeek、MiniMax、Z.ai、OpenRouter）を保存します。
3. データなしで画面を見るには、**プライバシー → データソース未接続時にサンプルを表示**をオンにします。サンプル値には `MOCK` と表示されます。

---

## 比較表ではなく適用範囲

TokenPilot は全プロバイダーを集めるダッシュボードではなく、狭く明確なツールです。

- **構造としてローカル優先。** 既定では各ツールがすでに書き出す使用量メタデータと、ユーザーが明示的に有効化した公式 API だけを読みます。ブラウザ Cookie は読みません。プロンプト本文・レスポンス本文は抽出・保存・表示・エクスポートしません。既定 OFF の[使用量の照会](docs/PRIVACY.md#opt-in-usage-lookups)だけが、明示的な同意後に、そのツールが保存したトークンまたはキーを読みます。
- **ラベルを混ぜない。** プロバイダーが報告したクォータ、ローカル活動、手動入力、推定値は別物として表示します。ローカル活動を公式の残量として提示しません。
- **プロバイダー数より検証済みの範囲。** ここにある 12 個のアダプターはテストで end-to-end に検証している範囲です。CodexBar は 100 以上のプロバイダーと macOS 14+ に対応し、ccusage と codeburn は成熟したクロスプラットフォーム CLI です。網羅性や Windows/Linux を優先するなら、それらを使ってください。

TokenPilot のニッチは、それらが一緒には提供しない組み合わせです。ネイティブで zero-cookie な macOS メニューバーアプリと読み取り専用 CLI を 1 つのバイナリで提供し、プライバシー境界を明示します。

---

## 主な画面と CLI

- **Menu bar**: プロバイダー名とパーセントを 2 段で表示。表示形式、配置（まとめる / 分ける）、幅、推移の表示を選べます。
- **Ledger ボード**: タブのない 1 列のポップオーバー。最上部に最も厳しい上限（残り %、リセットまでの時間、期間の経過、リセットまで持つかどうか（推定））、その下にプロバイダーが 1 行ずつ並び、最も厳しい期間を 2 つ横に表示します。行をクリックすると、ほかの期間、出典、今日の使用量、上限の履歴が開きます。
- **Inspector ウインドウ**: 使用状況、プロバイダー、通知、メニューバー、一般、プライバシー。
- **フローティング HUD**: 常に手前に表示する小さなパネル。メニューバー項目を右クリックして表示します。
- **詳細ウインドウ**: 予算、statusline の導入、実験的な機能、書き出し、ヒートマップ、シェアカードは Inspector → 一般 →「詳細」から別ウインドウで開きます。
- **CLI**: `tokenpilot summary`（今日の合計）、`tokenpilot statusline`、`tokenpilot blocks --watch`（現在の上限期間）、`tokenpilot stats|report|audit`、`tokenpilot export --format json|csv`。

---

## Provider 対応とプライバシー境界

TokenPilot は **使用量メタデータ** のみを扱い、プロンプト本文・レスポンス本文は抽出・保存・表示・エクスポートせず、ブラウザ Cookie と任意の Keychain 項目は読みません。Provider auth 素材は既定では読みません。例外は、同意してオンにする Claude、Codex、Grok、OpenCode Go、Kiro の使用量の照会です。そのツールが保存したトークンまたはキーをそのプロバイダーにだけ送り、メモリにだけ保持します。項目ごとの内容は [docs/PRIVACY.md](docs/PRIVACY.md#opt-in-usage-lookups) にあります。

- **Claude Code**: Statusline JSON とローカル JSONL fallback。同意制の使用量の照会（EXPERIMENTAL）も選べます。
- **Codex**: 明示的 ON の Limit Hints Connector、同意制の使用量の照会（EXPERIMENTAL）、手動 `/status` 推定、ローカル JSONL。
- **Antigravity CLI / 従来の Gemini telemetry**: `~/Library/Application Support/TokenPilot/antigravity-statusline.json` ブリッジと `~/.gemini/telemetry.log` に対応。
- **DeepSeek / MiniMax / Z.ai / OpenRouter**: Keychain 保存 API key による公式エンドポイント取得（DeepSeek は `/user/balance` の `topped_up_balance` を native currency で表示）。
- **Grok / xAI**: ローカル context 経路は `~/.grok/sessions/**/signals.json` の数値メタデータ（`100 - contextWindowUsage`）のみを読み、`auth.json` / OAuth token は読みません。別途、既定 OFF の EXPERIMENTAL OAuth 週間機能のみ明示的同意後に固定 `~/.grok/auth.json` をメモリ専用リクエストに利用します。
- **opencode / Kiro / Command Code / JetBrains**: ローカルセッション DB（読み取り専用）・クレジット・IDE キャッシュに対応。OpenCode Go と Kiro は同意制の上限の照会をオンにできます。

## Build / Test

```bash
make build-strict
make test
make bundle
```
