# TokenPilot

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-macOS%2015+-lightgrey.svg)](https://github.com/eowlsdh/TokenPilot)
[![Swift](https://img.shields.io/badge/Swift-6.0-orange.svg)](https://swift.org)

> **零 Cookie、纯 Swift 原生 macOS 菜单栏与 CLI AI 用量监控工具 — 开箱支持 12 个 AI 编程助手。**  
> 无第三方依赖、单二进制集成实时剩余配额、消耗速率预测、悬浮 HUD 与终端 `statusline`。
>
> TokenPilot 不隶属于 OpenAI、Anthropic、Google、DeepSeek、xAI、opencode 或 AWS/Kiro，也不是官方认证产品。

**系统要求：macOS 15.0 或更高版本**（macOS 26+ 支持原生 Liquid Glass）。

[English](README.md) · [한국어](README.ko.md) · [日本語](README.ja.md)

![TokenPilot 深色/浅色概览与 7 天历史趋势界面](docs/assets/readme-screenshot.png)

---

## 快速安装

```bash
brew install --cask eowlsdh/tap/tokenpilot
```

安装后即可同时使用 **`TokenPilot.app`** 与命令行工具 **`tokenpilot`**（`tokenpilot summary`、`tokenpilot statusline`、`tokenpilot blocks --watch`）。  
也可通过 `make bundle && open build/TokenPilot.app` 从源码构建（同时生成 `build/TokenPilot.zip`）。

---

## 为什么选择 TokenPilot？

| 特性对比 | TokenPilot | CodexBar | ccusage |
|---|---|---|---|
| **零 Cookie / 无需账号登录** | ✅ 默认仅读取本地元数据与可选官方 API | 含浏览器会话选项 | ✅ 本地 JSONL |
| **原生 macOS 菜单栏 + Bento 界面** | ✅ 纯 Swift / SwiftUI / Liquid Glass | ✅ Swift 菜单栏 | ❌ 仅 CLI |
| **置顶悬浮 HUD (`⌘⇧M`) + `⌘K` 面板** | ✅ 内置 | 弹窗为主 | ❌ 仅 CLI |
| **内置 CLI (`statusline` / `blocks --watch`)** | ✅ 单二进制一体集成 | 独立 CLI | ✅ CLI 工具 |
| **支持 12 个主流 AI 编程工具** | ✅ Claude, Codex, Antigravity, opencode, Kiro, Command Code, Grok, JetBrains, DeepSeek, MiniMax, Z.ai, OpenRouter | 主流助手 | Claude Code / Codex |
| **内置 5 种语言 + X/Threads 分享卡片** | ✅ EN / KO / JA / ZH-Hans / ZH-Hant | EN | EN |

---

## 核心界面与功能

- **菜单栏双行指标**：在菜单栏以独立或合并形式显示剩余百分比，支持宽度档位与迷你趋势条。
- **Bento 概览**：主视觉 Hero 卡片（剩余额度、重置倒计时、消耗速率与预计耗尽时间）+ 可点击切换焦点的双列提供方 Bento 卡片 + 快捷栏（`迷你 HUD` / `分享卡片` / `复制摘要`）。
- **历史统计与分享卡片**：7 天/月度/小时/5 小时区块趋势、12 周热力图、月底支出与缓存节省预测、模型/项目分布、JSON/CSV 导出以及隐私脱敏的 PNG 分享卡片。
- **命令行工具**：`tokenpilot summary`、`tokenpilot statusline`、`tokenpilot blocks --watch`、`tokenpilot export --format json|csv`。

---

## 支持的 Provider 与隐私边界

TokenPilot 仅处理 **用量元数据**，不会读取 prompt/response 正文、浏览器 Cookie 或任意 Keychain 项。默认不收集 Provider 认证材料；唯一例外是默认关闭的 EXPERIMENTAL/UNOFFICIAL Grok OAuth 周用量功能。

- **Claude Code**：Statusline JSON + 本地项目 JSONL。
- **Codex**：显式开启的 Limit Hints Connector、手动 `/status` 估算、本地 JSONL。
- **Antigravity CLI / 旧版 Gemini telemetry**：读取 `~/Library/Application Support/TokenPilot/antigravity-statusline.json` 与 `~/.gemini/telemetry.log`。
- **DeepSeek / MiniMax / Z.ai / OpenRouter**：使用用户保存在 Keychain 中的 API key 请求官方端点（DeepSeek 调用 `/user/balance` 并按原币种展示 `topped_up_balance`）。
- **Grok / xAI**：本地 context 路径仅读取 `~/.grok/sessions/**/signals.json` 的数值元数据（`100 - contextWindowUsage`），不读取 `auth.json` 或 OAuth token；仅在用户明确同意开启实验性周用量功能时，才会从固定路径 `~/.grok/auth.json` 内存读取一次用于 billing 请求。
- **opencode / Kiro / Command Code / JetBrains**：只读解析本地会话库 `opencode.db`、Kiro 额度、本地 JSONL 与 IDE 缓存。

## 构建与测试

```bash
make build-strict
make test
make bundle
```
