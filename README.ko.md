# TokenPilot

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-macOS%2015+-lightgrey.svg)](https://github.com/eowlsdh/TokenPilot)
[![Swift](https://img.shields.io/badge/Swift-6.0-orange.svg)](https://swift.org)

> **브라우저 쿠키 수집 없이 12개 AI 코딩 도구를 한눈에 보는 순수 Swift macOS 메뉴바·CLI 모니터.**  
> 서드파티 패키지 0개, 단일 바이너리로 실시간 잔여 한도·소진 속도·월간 비용 예측·터미널 상태 표시줄(`statusline`)을 모두 제공합니다.
>
> TokenPilot은 OpenAI, Anthropic, Google, DeepSeek, xAI, opencode, AWS/Kiro와 제휴하거나 공식 인증을 받은 제품이 아닙니다.

- **요구 사양**: **macOS 15.0 이상** (macOS 26+ 네이티브 Liquid Glass 지원)
- **앱 / CLI 타깃**: `TokenPilot.app` / `TokenMonitor` (`tokenpilot` CLI)
- **번들 산출물**: `build/TokenPilot.app`, `build/TokenPilot.zip`

[English](README.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md)

![TokenPilot 다크/라이트 개요 화면 및 7일 기록 화면](docs/assets/readme-screenshot.png)

---

## 10초 만에 설치하기

### Homebrew (권장)

```bash
brew install --cask eowlsdh/tap/tokenpilot
```

메뉴바 앱(`TokenPilot.app`)과 터미널 CLI(`tokenpilot`)가 한 번에 설치됩니다.

### GitHub Releases / 소스 빌드

- **Release ZIP**: [GitHub Releases](https://github.com/eowlsdh/TokenPilot/releases)에서 `TokenPilot.zip`을 받아 압축 해제 후 `TokenPilot.app`을 실행합니다. (ad-hoc 서명 빌드에서 Gatekeeper 경고가 뜨면 우클릭 → **열기(Open)** 선택)
- **소스 빌드**:
  ```bash
  git clone https://github.com/eowlsdh/TokenPilot.git
  cd TokenPilot
  make bundle
  open build/TokenPilot.app
  ```

---

## 왜 TokenPilot인가?

| 비교 항목 | TokenPilot | CodexBar | ccusage |
|---|---|---|---|
| **Zero-cookie / 계정 로그인 불필요** | ✅ 로컬 메타데이터 & 선택 API만 사용 | 웹 세션/쿠키 경로 포함 | ✅ 로컬 JSONL |
| **네이티브 macOS 메뉴바 + 벤토 UI** | ✅ 순수 Swift / SwiftUI / Liquid Glass | ✅ Swift 메뉴바 | ❌ CLI 전용 |
| **플로팅 HUD (`⌘⇧M`) + 커맨드 팔레트 (`⌘K`)** | ✅ 내장 | 팝오버 중심 | ❌ CLI 전용 |
| **단일 바이너리 CLI (`statusline`, `blocks --watch`)** | ✅ 앱에 내장 | 별도 CLI | ✅ CLI 중심 |
| **12개 AI 코딩 도구 기본 지원** | ✅ Claude, Codex, Antigravity, opencode, Kiro, Command Code, Grok, JetBrains, DeepSeek, MiniMax, Z.ai, OpenRouter | 주요 도구 | Claude Code, Codex 중심 |
| **서드파티 의존성 0개** | ✅ Apple 프레임워크만 사용 | 외부 의존성 포함 | Node / npm / Rust |
| **5개 국어 + X/Threads 공유 카드** | ✅ 한/영/일/중(간/번) 기본 내장 | 영어 중심 | 영어 중심 |

---

## 주요 화면 및 기능

- **메뉴바 2단 지표**: 선택된 AI의 이름과 남은 퍼센트를 개별 `NSStatusItem` 또는 통합 항목으로 배치하고, 너비(`전체/표준/좁게`)·미니 잔여 바를 고를 수 있습니다.
- **벤토 개요(Overview)**: 상단 Accent Edge Hero 카드(남은 한도, 리셋 카운트다운, 오늘 토큰, 분당 소진 속도, 예상 소진 시각) + 클릭 한 번으로 Hero를 전환하는 2열 제공자 벤토 그리드 + `미니 HUD` / `공유 카드` / `요약 복사` 빠른 실행 바.
- **기록(History) & 공유 카드**: 7일/월별/시간대별/5시간 블록 차트, 12주 활동 히트맵, 월말 예상 비용·캐시 절감액 예측, 모델/프로젝트별 사용량, JSON/CSV 내보내기 및 X/Threads용 PNG 공유 카드(`Dark` / `Aurora` / `Light`).
- **설정(Settings)**: 원클릭 빠른 이동(`소스`, `알림`, `일반`, `개인정보 보호`), Provider Diagnostics, Codex Limit Hints Connector, DeepSeek 잔액 설정, macOS·Telegram·Discord 알림, 5개 언어 지원.
- **단일 바이너리 CLI**: `TokenPilot summary`, `TokenPilot statusline`, `TokenPilot blocks --watch`, `TokenPilot stats|report|audit|export`.

---

## Provider 지원 및 신뢰 경계

TokenPilot은 사용량 **메타데이터** 중심으로 동작합니다. 프롬프트/응답 본문, 브라우저 쿠키, 임의 Keychain 항목은 읽지 않습니다. Provider auth 자료는 기본적으로 수집하지 않으며, 유일한 예외는 기본 OFF 상태인 EXPERIMENTAL/UNOFFICIAL Grok OAuth 주간 기능입니다.

- **Claude Code**: statusline JSON + 로컬 프로젝트 JSONL fallback (5시간/주간 rate limit, 컨텍스트, 토큰/비용).
- **Codex**: opt-in `codex app-server` 한도 힌트 → 수동 `/status` 스냅샷 → 로컬 활동 JSONL(`EXPERIMENTAL`, official web quota 아님).
- **Antigravity CLI / 레거시 Gemini telemetry**: `~/Library/Application Support/TokenPilot/antigravity-statusline.json` 브리지 및 `~/.gemini/telemetry.log` 지원. 프롬프트·이메일·워크스페이스 경로·인증 정보는 저장하지 않습니다.
- **opencode / Kiro / Command Code / JetBrains**: 읽기 전용 로컬 세션 DB(`opencode.db`), Kiro 크레딧(`usage_summary`), 로컬 JSONL, IDE 캐시(`AIAssistantQuotaManager2.xml`) 지원.
- **DeepSeek / MiniMax / Z.ai / OpenRouter**: 사용자가 Keychain에 저장한 API key로만 공식 잔액/사용량 API 호출(DeepSeek는 `/user/balance`의 `topped_up_balance`를 native currency로 표시하며 실패 시 stale/manual fallback 구분 표시).
- **Grok / xAI**: 로컬 context 경로는 `~/.grok/sessions/**/signals.json`의 숫자 메타데이터(`100 - contextWindowUsage`)만 읽으며 `auth.json`/OAuth 토큰을 읽지 않습니다. 별도의 기본 OFF EXPERIMENTAL OAuth 주간 기능만 명시적 동의 후 고정 `~/.grok/auth.json`을 메모리 전용 1회 billing 요청에 사용합니다.

---

## Privacy / Security 경계

- **읽지 않음**: 브라우저 쿠키, 프롬프트/응답 본문, 타 앱 Keychain 항목, 로컬 context 경로에서의 `auth.json`, Codex auth 파일.
- **외부 전송**: 기본값 없음. 사용자가 켠 DeepSeek/MiniMax/Z.ai/OpenRouter 공식 API 및 Telegram/Discord 알림만 전송하며, `export`/`statusline`에는 경로·시크릿·웹훅이 절대 포함되지 않습니다. 상세 내용은 [docs/PRIVACY.md](docs/PRIVACY.md)와 [SECURITY.md](SECURITY.md) 참고.

---

## 현재 검증 상태

이 문서는 특정 머신의 오래된 통과 결과를 고정 기록하지 않습니다. 릴리스 검증은 현재 checkout에서 다시 실행한 명령, 실행자/날짜, 주요 환경, 산출물 hash, 실패/차단 사유를 함께 남길 때만 유효합니다.

현재 문서 변경에서 새로 첨부한 증거:
- 빌드/테스트/번들/verify 실행 결과: 없음. 아래 명령은 재현 절차이며 최신 통과 기록이 아닙니다.
- 앱 bundle/zip 상태: 새로 확인하지 않음. 릴리스 전 `docs/verification/developer-id-capacity-release.md`의 evidence table에 현재 결과를 기록해야 합니다.

재현 명령:

```bash
make build-strict
make test
make bundle
make verify
```
