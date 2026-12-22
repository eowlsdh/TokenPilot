# TokenPilot

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-macOS%2015+-lightgrey.svg)](https://github.com/eowlsdh/TokenPilot)
[![Swift](https://img.shields.io/badge/Swift-6.0-orange.svg)](https://swift.org)

> **零 Cookie、纯 Swift 原生 macOS 菜单栏与 CLI AI 用量监控工具 — 开箱支持 12 个 AI 编程助手。**  
> 无第三方依赖、单二进制集成实时剩余配额、消耗速率预测、悬浮 HUD 与终端 `statusline`。
>
> TokenPilot 不隶属于 OpenAI、Anthropic、Google、DeepSeek、xAI、opencode 或 AWS/Kiro，也不是官方认证产品。

**系统要求：macOS 15.0 或更高版本**。

[English](README.md) · [한국어](README.ko.md) · [日本語](README.ja.md)

![TokenPilot Ledger 面板的深色与浅色界面，以及 Inspector 的提供方页面，示例数据](docs/assets/readme-screenshot.png)

<sub>图中是示例数据，不是真实账户。应用的中文为机器翻译，尚未经母语者校对。</sub>

> **本页介绍的是当前源码。** 通过 Homebrew 和 Release ZIP 安装的 v1.0.0 仍是带标签页的旧版弹窗。Ledger 面板和 Inspector 窗口会随下一个版本发布。想现在使用，请从源码构建（`make bundle && open build/TokenPilot.app`）。

---

## 快速安装

```bash
brew install --cask eowlsdh/tap/tokenpilot
```

安装后即可同时使用 **`TokenPilot.app`** 与命令行工具 **`tokenpilot`**（`tokenpilot summary`、`tokenpilot statusline`、`tokenpilot blocks --watch`）。  
也可通过 `make bundle && open build/TokenPilot.app` 从源码构建（同时生成 `build/TokenPilot.zip`）。

> **ad-hoc 构建提示：** 在 notarized 构建发布前，Homebrew 会给应用添加 quarantine 属性。如果 `tokenpilot` 卡住或打开应用而不输出，请先核对 SHA-256，再移除该属性：
>
> ```bash
> xattr -dr com.apple.quarantine "/Applications/TokenPilot.app"
> ```
>
> notarized 版本不需要此步骤。

### 首次运行

1. 点击菜单栏项目。Claude Code、Codex、Antigravity、opencode、Kiro 和 DeepSeek 默认开启。数据来自各工具已经保存在这台 Mac 上的文件。例外：DeepSeek 需要 API 密钥，Antigravity 需要一次性连接设置（**设置 → 通用 → 打开高级设置 → 设置指南**）。
2. 如果缺少某一项，请在弹窗的**设置 → 提供方**中开启它、选择记录文件夹，或保存 API 密钥（DeepSeek、MiniMax、Z.ai、OpenRouter）。
3. 想在没有数据时查看界面，请开启**隐私 → 未连接数据源时预览示例数据**。示例值会标注 `MOCK`。

---

## 不是对比表，而是适用范围

TokenPilot 不是汇集所有 provider 的仪表盘，而是一个范围明确的小工具。

- **结构上本地优先。** 默认只读取各工具已经写出的用量元数据，以及用户显式启用的官方 API。不读取浏览器 Cookie；prompt/response 正文不会被提取、存储、显示或导出；只有默认关闭的[用量查询](docs/PRIVACY.md#opt-in-usage-lookups)在获得明确同意后，才会读取对应工具保存的令牌或密钥。
- **不混用标签。** provider 上报的配额、本地活动、手动输入和估算值分别显示。不会把本地活动当作官方剩余额度。
- **重验证范围，不重 provider 数量。** 这里的 12 个适配器都经过端到端测试。CodexBar 支持 100+ provider 和 macOS 14+；ccusage 与 codeburn 是成熟的跨平台 CLI。如果你优先考虑覆盖范围或 Windows/Linux，请用它们。

TokenPilot 的定位是它们没有同时提供的组合：一个原生、zero-cookie 的 macOS 菜单栏应用和一个只读 CLI，打包在同一个二进制里，并明确隐私边界。

---

## 核心界面与功能

- **菜单栏双行指标**：分两行显示提供方名称和百分比，可选择显示方式、合并或分开、宽度以及趋势样式。
- **Ledger 面板**：没有标签页的单列弹窗。顶部是最紧张的限额（剩余 %、距重置的时间、周期已过多少、能否撑到重置（估计）），下面每个提供方一行，并排显示最紧张的两个周期。点击一行可展开其他周期、来源、今日用量和限额历史。底部是今天的令牌数和费用。
- **Inspector 窗口**：用量、提供方、提醒、菜单栏、通用、隐私。
- **悬浮 HUD**：始终置顶的小面板，右键点击菜单栏项目即可打开。
- **高级窗口**：预算、statusline 安装、实验功能、导出、热力图和分享卡片可在 Inspector → 通用 →「高级」中以单独窗口打开。
- **命令行工具**：`tokenpilot summary`（今日合计）、`tokenpilot statusline`、`tokenpilot blocks --watch`（当前限额周期）、`tokenpilot stats|report|audit`、`tokenpilot export --format json|csv`。

---

## 支持的 Provider 与隐私边界

TokenPilot 仅处理 **用量元数据**，不会提取、存储、显示或导出 prompt/response 正文，也不会读取浏览器 Cookie 或任意 Keychain 项。默认不读取 Provider 认证材料。例外是经你同意后开启的 Claude、Codex、Grok、OpenCode Go、Kiro 用量查询：只把对应工具保存的令牌或密钥发送给该 provider，并且只保留在内存中。每一项读取的内容见 [docs/PRIVACY.md](docs/PRIVACY.md#opt-in-usage-lookups)。

- **Claude Code**：Statusline JSON + 本地项目 JSONL；可选择开启需同意的用量查询（EXPERIMENTAL）。
- **Codex**：显式开启的 Limit Hints Connector、需同意的用量查询（EXPERIMENTAL）、手动 `/status` 估算、本地 JSONL。
- **Antigravity CLI / 旧版 Gemini telemetry**：读取 `~/Library/Application Support/TokenPilot/antigravity-statusline.json` 与 `~/.gemini/telemetry.log`。
- **DeepSeek / MiniMax / Z.ai / OpenRouter**：使用用户保存在 Keychain 中的 API key 请求官方端点（DeepSeek 调用 `/user/balance` 并按原币种展示 `topped_up_balance`）。
- **Grok / xAI**：本地 context 路径仅读取 `~/.grok/sessions/**/signals.json` 的数值元数据（`100 - contextWindowUsage`），不读取 `auth.json` 或 OAuth token；仅在用户明确同意开启实验性周用量功能时，才会从固定路径 `~/.grok/auth.json` 内存读取一次用于 billing 请求。
- **opencode / Kiro / Command Code / JetBrains**：只读解析本地会话库 `opencode.db`、Kiro 额度、本地 JSONL 与 IDE 缓存。OpenCode Go 和 Kiro 可开启需同意的限额查询。

## 构建与测试

```bash
make build-strict
make test
make bundle
```
