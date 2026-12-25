# TokenPilot

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-macOS%2015+-lightgrey.svg)](https://github.com/eowlsdh/TokenPilot)
[![Swift](https://img.shields.io/badge/Swift-6.0-orange.svg)](https://swift.org)

> **브라우저 쿠키 수집 없이 12개 AI 코딩 도구를 한눈에 보는 순수 Swift macOS 메뉴바·CLI 모니터.**  
> 서드파티 패키지 0개, 단일 바이너리로 실시간 잔여 한도·소진 속도·월간 비용 예측·터미널 상태 표시줄(`statusline`)을 모두 제공합니다.
>
> TokenPilot은 OpenAI, Anthropic, Google, DeepSeek, xAI, opencode, AWS/Kiro와 제휴하거나 공식 인증을 받은 제품이 아닙니다. TokenPilot 이름과 로고는 이 프로젝트의 것이며 MIT 라이선스는 이름의 사용을 허락하지 않습니다.

- **요구 사양**: **macOS 15.0 이상**
- **앱 / CLI 타깃**: `TokenPilot.app` / `TokenMonitor` (`tokenpilot` CLI)
- **번들 산출물**: `build/TokenPilot.app`, `build/TokenPilot.zip`

[English](README.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md)

![TokenPilot Ledger 보드의 다크·라이트 화면과 Inspector의 공급자 페이지, 샘플 데이터](docs/assets/readme-screenshot.png)

<sub>실제 계정이 아닌 샘플 데이터입니다. 앱은 한국어를 지원합니다.</sub>

---

## 10초 만에 설치하기

### Homebrew (권장)

```bash
brew install --cask eowlsdh/tap/tokenpilot
```

메뉴바 앱(`TokenPilot.app`)과 터미널 CLI(`tokenpilot`)가 한 번에 설치됩니다.

> **ad-hoc 빌드 안내:** notarized 빌드가 나오기 전까지 Homebrew는 앱에 quarantine 속성을 붙입니다. `tokenpilot`이 멈추거나 출력 대신 앱을 열면 SHA-256을 확인한 뒤 속성을 제거하세요.
>
> ```bash
> xattr -dr com.apple.quarantine "/Applications/TokenPilot.app"
> ```
>
> notarized 릴리스에서는 필요하지 않습니다.

### GitHub Releases / 소스 빌드

- **Release ZIP**: [GitHub Releases](https://github.com/eowlsdh/TokenPilot/releases)에서 `TokenPilot.zip`을 받아 압축 해제 후 `TokenPilot.app`을 실행합니다. (ad-hoc 서명 빌드는 공증을 받지 않아 처음 열 때 macOS가 막습니다. 한 번 연 뒤 **시스템 설정 → 개인정보 보호 및 보안**에서 아래로 내려가 **그래도 열기**를 누르세요.)
- **소스 빌드**:
  ```bash
  git clone https://github.com/eowlsdh/TokenPilot.git
  cd TokenPilot
  make bundle
  open build/TokenPilot.app
  ```

### 처음 실행하면

1. 메뉴바 항목을 클릭합니다. Claude Code, Codex, Antigravity, opencode, Kiro, DeepSeek이 기본으로 켜져 있습니다. 각 도구가 이 Mac에 이미 남긴 파일에서 읽습니다. 다만 DeepSeek은 API 키가, Antigravity는 한 번의 연결 설정(**설정 → 일반 → 고급 설정 열기 → 설정 가이드**)이 필요합니다.
2. 빠진 것이 있으면 팝오버의 **설정 → 공급자**에서 공급자를 켜거나, 기록 폴더를 고르거나, API 키(DeepSeek, MiniMax, Z.ai, OpenRouter)를 저장합니다.
3. 데이터 없이 둘러보려면 **개인정보 → 연결된 데이터가 없을 때 샘플 보기**를 켭니다. 샘플 값에는 `MOCK`이 표시됩니다.

---

## 비교표가 아니라 적용 범위

TokenPilot은 모든 provider를 모으는 대시보드가 아니라, 좁고 명확한 도구입니다.

- **구조적으로 로컬 우선.** 기본적으로 각 도구가 이미 남기는 사용량 메타데이터와, 사용자가 명시적으로 켠 공식 API만 읽습니다. 브라우저 쿠키는 읽지 않으며, 프롬프트/응답 본문은 추출·저장·표시·내보내기하지 않습니다. 기본 OFF인 [사용량 조회](docs/PRIVACY.md#opt-in-usage-lookups)만 명시적 동의 후 해당 도구가 저장한 토큰이나 키를 읽습니다.
- **라벨을 섞지 않음.** provider가 보고한 한도, 로컬 활동, 수동 입력, 추정치는 서로 다른 것으로 표시됩니다. 로컬 활동을 공식 잔여 한도처럼 보여주지 않습니다.
- **provider 수보다 검증된 표면.** 여기 있는 12개 어댑터는 테스트가 끝까지 검증하는 범위입니다. CodexBar는 100개 이상의 provider와 macOS 14+를 지원하고, ccusage와 codeburn은 성숙한 크로스 플랫폼 CLI입니다. 범위나 Windows/Linux가 우선이면 그쪽이 맞습니다.

TokenPilot의 틈새는 그들이 함께 제공하지 않는 조합입니다. 네이티브 zero-cookie macOS 메뉴바 앱과 읽기 전용 CLI를 하나의 바이너리로 제공하고, 프라이버시 경계를 명시합니다.

---

## 주요 화면 및 기능

- **팝오버 = Ledger 보드 하나**: 탭이 없습니다. 맨 위에 가장 빡빡한 한도(남은 %, 리셋까지 남은 시간, 창이 지난 정도, 이대로 버티는지(추정))가 있고, 아래에 공급자가 한 줄씩 나옵니다. 가장 빡빡한 창 두 개를 나란히 보여 주고, 행을 누르면 나머지 창·출처·오늘 사용량·한도 이력이 펼쳐집니다. 맨 아래는 오늘 토큰과 비용입니다. ⌘R 새로고침, ⌘, 설정.
- **Inspector 창(분리)**: 사용량(기간·모델·공급자별), 공급자(켜기, 소스 폴더, API 키, 연결 확인), 알림(채널·임계값), 메뉴바(표시 방식·배치·너비·추세·단축키), 일반, 개인정보.
- **메뉴바 2단 지표**: 공급자 이름과 퍼센트를 두 줄로 보여 줍니다. 표시 방식(`자세히/간단히/공급자별/아이콘만`), 배치(`합치기/나누기`), 너비(`전체/표준/좁게`), 추세(`추세선/막대/끔`)를 고를 수 있습니다.
- **플로팅 HUD**: 항상 위에 떠 있는 작은 패널입니다. 메뉴바 항목을 우클릭해 켭니다.
- **고급 창**: 예산, 상태줄 설치, 실험 기능, 내보내기, 히트맵, 공유 카드는 Inspector → 일반 → "고급"에서 별도 창으로 열립니다.
- **단일 바이너리 CLI**: `tokenpilot summary`(오늘 합계), `tokenpilot statusline`(상태 표시줄 한 줄), `tokenpilot blocks --watch`(현재 한도 창), `tokenpilot stats|report|audit|export`. `tokenpilot capture`는 Claude Code 한도를 저장할 때 씁니다(아래 "Claude Code 한도 연결").

---

## Provider 지원 및 신뢰 경계

TokenPilot은 사용량 **메타데이터** 중심으로 동작합니다. 프롬프트/응답 본문은 추출·저장·표시·내보내기하지 않고, 브라우저 쿠키와 임의 Keychain 항목은 읽지 않습니다. Provider auth 자료는 기본적으로 읽지 않습니다. 예외는 직접 동의하고 켜는 Claude·Codex·Grok·OpenCode Go·Kiro 사용량 조회입니다. 해당 도구가 저장한 토큰이나 키를 그 provider에게만 보내고 메모리에만 둡니다. 항목별로 무엇을 읽는지는 [docs/PRIVACY.md](docs/PRIVACY.md#opt-in-usage-lookups)에 있습니다.

- **Claude Code**: statusline JSON + 로컬 프로젝트 JSONL fallback (5시간/주간 rate limit, 컨텍스트, 토큰/비용). 동의형 사용량 조회(EXPERIMENTAL) 선택 가능.
- **Codex**: opt-in `codex app-server` 한도 힌트, 동의형 사용량 조회(EXPERIMENTAL), 수동 `/status` 스냅샷, 로컬 활동 JSONL(`EXPERIMENTAL`, official web quota 아님).
- **Antigravity CLI / 레거시 Gemini telemetry**: `~/Library/Application Support/TokenPilot/antigravity-statusline.json` 브리지 및 `~/.gemini/telemetry.log` 지원. 프롬프트·이메일·워크스페이스 경로·인증 정보는 저장하지 않습니다.
- **opencode / Kiro / Command Code / JetBrains**: 읽기 전용 로컬 세션 DB(`opencode.db`), Kiro 크레딧(`usage_summary`), 로컬 JSONL, IDE 캐시(`AIAssistantQuotaManager2.xml`) 지원. OpenCode Go와 Kiro는 동의형 한도 조회를 켤 수 있습니다.
- **DeepSeek / MiniMax / Z.ai / OpenRouter**: 사용자가 Keychain에 저장한 API key로만 공식 잔액/사용량 API 호출(DeepSeek는 `/user/balance`의 `topped_up_balance`를 native currency로 표시하며 실패 시 stale/manual fallback 구분 표시).
- **Grok / xAI**: 로컬 context 경로는 `~/.grok/sessions/**/signals.json`의 숫자 메타데이터(`100 - contextWindowUsage`)만 읽으며 `auth.json`/OAuth 토큰을 읽지 않습니다. 별도의 기본 OFF EXPERIMENTAL OAuth 주간 기능만 명시적 동의 후 고정 `~/.grok/auth.json`을 메모리 전용 1회 billing 요청에 사용합니다.

### Claude Code 한도 연결

Claude Code는 5시간·주간 한도를 상태줄 명령에만 알려 줍니다.

1. **Inspector → 공급자**의 Claude Code 아래에서 **연결 명령 복사**를 누릅니다.
2. 터미널에 한 번 붙여넣습니다. `CLAUDE_CONFIG_DIR`을 쓰면 그 값이 설정된 셸에서 실행하세요.
3. Claude Code에서 다음 응답을 받으면 "연결됨"으로 바뀝니다. 한도는 구독 계정에서만 나옵니다.

명령은 `settings.json`을 백업한 뒤 `statusLine`만 바꿉니다. 쓰던 상태줄은 그대로 실행되고, TokenPilot의 `capture`가 상태줄 JSON의 사본을 받습니다. `capture`는 한도, 토큰 수, 모델 이름, 세션 비용만 저장하고 경로와 세션 ID를 포함한 나머지는 버립니다. 같은 자리의 **해제 명령 복사**로 이전 상태줄로 되돌립니다. 명령은 `jq`를 쓰며, Mac에 없으면 그렇다고 알리고 아무것도 바꾸지 않습니다.

---

## Privacy / Security 경계

- **읽거나 보관하지 않음**: 브라우저 쿠키, 프롬프트/응답 본문(추출·저장·표시·내보내기 없음), 타 앱 Keychain 항목, 로컬 context 경로에서의 `auth.json`.
- **기본값에서는 읽지 않음**: 각 도구가 저장한 토큰과 자격 증명 파일(Claude, Codex, Grok, opencode, Kiro). 동의형 사용량 조회를 켰을 때만 읽고, 메모리에만 두며 저장하지 않습니다.
- **외부 전송**: 기본값 없음. 사용자가 켠 DeepSeek/MiniMax/Z.ai/OpenRouter 공식 API, 동의형 사용량 조회, Codex 한도 힌트, 연결을 모두 확인할 때의 상태 페이지, Telegram/Discord 알림만 전송하며, `export`/`statusline`에는 경로·시크릿·웹훅이 절대 포함되지 않습니다. 프로젝트별로 나누는 `export --instances`에만 프로젝트 폴더 이름이 들어갑니다. 상세 내용은 [docs/PRIVACY.md](docs/PRIVACY.md)와 [SECURITY.md](SECURITY.md) 참고.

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
