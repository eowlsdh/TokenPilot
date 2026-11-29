# TokenPilot Launch Kit

Use this checklist and copy set when publishing the first GitHub Release (`v1.0.0`) and Homebrew Tap (`eowlsdh/homebrew-tap`).

---

## Pre-Launch Release & Tap Checklist

1. Create and push the first release tag from clean `main`:
   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```
2. Wait for `.github/workflows/release.yml` to publish:
   - `TokenPilot.zip`
   - `TokenPilot.zip.sha256`
   - `tokenpilot.rb` (rendered Homebrew Cask)
3. Create the public tap repository `https://github.com/eowlsdh/homebrew-tap` and copy the downloaded `tokenpilot.rb` into `Casks/tokenpilot.rb`.
4. Verify one-line installation on a clean macOS 15+ machine:
   ```bash
   brew install --cask eowlsdh/tap/tokenpilot
   tokenpilot summary
   ```

---

## Show HN (Hacker News)

**Title**
> Show HN: TokenPilot – Zero-cookie macOS menu bar and CLI monitor for 12 AI coding agents

**Maker Comment**
> Hey HN, I built TokenPilot because I was jumping between Claude Code, Codex, Antigravity, DeepSeek, opencode, and Kiro all day and kept hitting sudden 5-hour or weekly walls mid-task.
>
> Most quota trackers either scrape browser cookies, only support one tool, or ship a heavy Electron shell. TokenPilot is 100% pure Swift (zero third-party Swift packages) and packages both a native macOS 15+ menu bar app (`⌘K` command palette, 2-column Bento overview, floating HUD) and a read-only CLI (`tokenpilot statusline`, `tokenpilot blocks --watch`, `tokenpilot export`) in a single bundle.
>
> Security & privacy boundaries were the main constraint:
> - Never reads browser cookies, prompts, responses, or arbitrary Keychain items.
> - Separates provider-reported quota from local token activity and experimental estimates so estimated logs never masquerade as official provider limits.
> - Optional API keys (DeepSeek/MiniMax/Z.ai/OpenRouter) live only in TokenPilot's own macOS Keychain item and never touch logs or exports.
>
> Install via Homebrew: `brew install --cask eowlsdh/tap/tokenpilot`
> Repo: https://github.com/eowlsdh/TokenPilot
>
> Would love feedback on what agent adapters or CLI workflows you rely on most!

---

## GeekNews (Show GN — 한국어)

**제목**
> Show GN: TokenPilot – 브라우저 쿠키 수집 없이 12개 AI 코딩 도구를 한눈에 보는 macOS 메뉴바·CLI 모니터

**본문**
> Claude Code, Codex, Antigravity CLI, opencode, Kiro, DeepSeek 등을 섞어 쓰다 보면 작업 도중 갑자기 5시간/주간 한도에 걸릴 때가 많아서 만든 오픈소스 macOS 유틸리티입니다.
>
> **핵심 특징**
> - **Zero-cookie / Zero-account**: 브라우저 쿠키·프롬프트·응답 본문을 읽지 않고 로컬 메타데이터와 공식 잔액 API(선택)만 확인합니다.
> - **순수 Swift 무의존성**: 서드파티 패키지 0개로 만든 네이티브 SwiftUI/AppKit 앱 + 단일 바이너리 CLI(`tokenpilot statusline`, `blocks --watch`, `export`) 통합.
> - **한눈에 보는 벤토 UI**: 메뉴바 개별/통합 2단 퍼센트 + 클릭 한 번으로 전환되는 Hero 카드 & 2열 제공자 벤토 타일 + 플로팅 HUD(`⌘⇧M`) + 커맨드 팔레트(`⌘K`).
> - **X / Threads 공유 카드**: 개인 경로나 프롬프트를 뺀 토큰·절감액 요약 PNG 카드 내보내기 내장.
>
> 설치: `brew install --cask eowlsdh/tap/tokenpilot`
> GitHub: https://github.com/eowlsdh/TokenPilot

---

## X / Threads Launch Thread

### English
> Built **TokenPilot** — a zero-cookie, pure-Swift macOS menu bar app + CLI for 12 AI coding agents (Claude Code, Codex, Antigravity, opencode, Kiro, DeepSeek, Grok, JetBrains, MiniMax, Z.ai, OpenRouter).
>
> • Live remaining % in your menu bar
> • Bento overview + floating HUD (`⌘⇧M`) + `⌘K` palette
> • Built-in `tokenpilot statusline` & `blocks --watch` CLI
> • Zero browser cookies, zero third-party deps
>
> `brew install --cask eowlsdh/tap/tokenpilot`
> https://github.com/eowlsdh/TokenPilot

### 한국어
> Claude Code · Codex · Antigravity · opencode · DeepSeek 등 12개 AI 코딩 도구의 남은 한도와 사용량을 한 번에 보는 오픈소스 맥 앱 **TokenPilot**을 공개합니다.
>
> - 브라우저 쿠키 수집 없는 로컬 우선 설계
> - 순수 Swift 무의존성 + macOS 메뉴바 2단 표시 + 2열 벤토 UI + 플로팅 HUD
> - `tokenpilot statusline` / `blocks --watch` CLI 단일 바이너리 내장
>
> `brew install --cask eowlsdh/tap/tokenpilot`
> https://github.com/eowlsdh/TokenPilot

---

## Reddit (`r/ClaudeAI` / `r/macapps`) & Japan / China Angles

- **Reddit (`r/macapps` / `r/ClaudeAI`)**: Emphasize zero-cookie privacy + pure Swift + single binary giving both macOS menu bar percentages and `ccusage`-compatible `statusline` / `blocks --watch`. Include 15s dark/light demo GIF and Homebrew one-liner.
- **Japan (Zenn / Qiita / X)**: Highlight native Japanese localization (`ja` built-in), native Apple Silicon Swift speed, and combined GUI + `tokenpilot statusline` workflow alongside `ccusage`.
- **China (V2EX / Linux.do)**: Highlight out-of-the-box support for `DeepSeek` (`/user/balance`), `MiniMax`, `Z.ai`, `opencode`, `Claude Code`, `Codex`, plus Simplified & Traditional Chinese UI and zero proxy/cookie requirements.
