# TokenPilot 설정 가이드 — 데이터 소스와 보안 경계

TokenPilot이 Claude Code, Gemini/Antigravity, Codex 사용량과 Grok Build local context metadata를 가져오는 방법 및 각 설정의 신뢰도/보안 경계를 설명합니다.

**업데이트**: 2026-07-17 KST

---

## 개요

| Provider | 데이터 소스 | 기본 경로/대상 | 방식 | 기본 네트워크 |
|---|---|---|---|---|
| Claude Code | statusline JSON + local JSONL fallback | `~/Library/Application Support/TokenPilot/claude-statusline.json`, `~/.claude/projects/` | 파일 파싱 | 없음 |
| Gemini / Antigravity | exact local metadata files | `~/Library/Application Support/TokenPilot/antigravity-statusline.json`, `~/.gemini/telemetry.log` | strict file-name parsing | 없음 |
| Codex | manual snapshot + local activity beta | `CODEX_HOME/sessions`, `~/.codex/sessions`, macOS home fallback | 수동 입력 + 실험적 local JSONL 파싱 | 없음 |
| Codex Limit Hints Connector | Codex CLI app-server limit-hints RPC | 로컬 `codex app-server` + JSONL app-server RPC `account/rateLimits/read` | **명시 opt-in 로컬 app-server/RPC 요청** | 사용자가 켠 경우만 |
| Grok Build | local context metadata | `~/.grok/sessions/**/signals.json` | 제한된 로컬 JSON 파싱 | 없음 |

기본값에서는 네트워크 usage 요청이나 provider subprocess 호출이 없습니다. Grok Build metadata, Gemini/Antigravity local metadata, 그리고 Codex local activity는 모두 local context 정보이며 provider quota나 API billing과 비교할 수 없습니다. Codex Limit Hints Connector와 Telegram/Discord test/alert send는 사용자가 직접 켠 경우에만 동작합니다.

---

## 1. Claude Code

### 상태라인 파일 활성화

Claude Code는 statusline JSON을 만들도록 구성하면 TokenPilot이 한도/토큰 정보를 읽을 수 있습니다.

권장 파일:

```text
~/Library/Application Support/TokenPilot/claude-statusline.json
```

### 파싱 필드

| 필드 경로 | 설명 |
|---|---|
| `rate_limits.five_hour.used_percentage` | 5시간 사용률 (%) |
| `rate_limits.five_hour.resets_at` | 5시간 리셋 시간 |
| `rate_limits.seven_day.used_percentage` | 주간 사용률 (%) |
| `rate_limits.seven_day.resets_at` | 주간 리셋 시간 |
| `context_window.current_usage.*` | input/output/cache 토큰 |
| `cost.total_cost_usd` | 제공되는 경우의 비용 메타데이터 |
| `model.display_name` | 모델 이름 |

### 상태 조건

| 조건 | 신뢰도 | 상태 메시지 예시 |
|---|---:|---|
| 파일 없음 | Low | `Connect Claude statusline` |
| 유효한 최신 데이터 | High | `Connected` |
| 유효하지만 오래됨 | Medium | `STALE · older than 2 minutes` |
| JSON 파싱 실패 | Low | `Invalid JSON` |
| statusline 없음, local JSONL 사용 | Medium | `Local JSONL · rate limits unavailable` |

---

## 2. Gemini / Antigravity local metadata

### 허용 파일

TokenPilot은 다음의 **정확한 파일명**만 읽습니다.

```text
~/Library/Application Support/TokenPilot/antigravity-statusline.json
~/.gemini/telemetry.log
```

`antigravity-statusline.json`은 Antigravity CLI custom `statusLine`이 기록한 context-window token metadata용 파일입니다. `telemetry.log`는 legacy Gemini telemetry용 파일입니다. TokenPilot은 chat/session JSON, 임시 디렉터리, history 디렉터리 및 그 밖의 Gemini JSON 파일을 열거나 파싱하기 전에 거부합니다.

### 파싱 필드

| 필드 | 설명 |
|---|---|
| `input_token_count` | 입력 토큰 |
| `output_token_count` | 출력 토큰 |
| `cached_content_token_count` | 캐시 토큰 |
| `thoughts_token_count` | reasoning 토큰 |
| `tool_token_count` | 도구 호출 토큰 |
| `context_window.total_input_tokens` / `total_output_tokens` | Antigravity context window token total |
| `context_window.current_usage.*` | Antigravity current turn input/output/cache token metadata |
| `total_token_count` | 전체 토큰. 있으면 component 합계보다 우선 |
| `model` | 모델 이름 |
| `duration_ms` | 요청 소요 시간 |
| `auth_type` | 인증 타입 메타데이터 |

이 값은 로컬 context metadata이며 Gemini provider quota나 API billing이 아닙니다.

### 집계 기간

| 기간 | 기준 |
|---|---|
| Today | 해당 날짜 00:00부터 현재까지 |
| Last 7 days | 최근 7일 |
| This month | 월 첫째 날부터 현재까지 |

---

## 3. Codex — Manual / Local Activity Beta

Codex는 Claude statusline이나 Antigravity statusLine/Gemini telemetry처럼 안정적으로 문서화된 공식/로컬 사용량 파일이 없습니다. TokenPilot은 기본적으로 다음 범위만 사용합니다.

1. 사용자가 직접 입력한 `/status` / manual web snapshot
2. 로컬 session JSONL의 `token_count` row 기반 local activity beta

### 자동 경로 탐색 순서

TokenPilot은 local activity 탐색에서 credential 파일을 제외하고 아래 session 후보만 확인합니다.

1. `CODEX_HOME/sessions`
2. `CODEX_HOME/archived_sessions`
3. 현재 프로세스 `HOME`의 `.codex/sessions`
4. 현재 프로세스 `HOME`의 `.codex/archived_sessions`
5. Hermes profile HOME처럼 실제 macOS 사용자 홈과 다른 경우 macOS user-home fallback

### 수동 입력 항목

| 항목 | 설명 |
|---|---|
| Plan Label | 플랜 이름 |
| 5h Usage % | 5시간 사용률 |
| Weekly Usage % | 주간 사용률 |
| Reset Time | 리셋 시간 텍스트 |
| Notes | 메모 |
| Pasted `/status` output | Codex `/status` 출력 텍스트 |

### 신뢰도 정책

| 소스 | 신뢰도 | 표시 원칙 |
|---|---:|---|
| 데이터 없음 | Manual/Low | manual fallback |
| `/status` 또는 manual input | Medium 이하 | `manual`/`est.` 명시 |
| local session JSONL | Medium 이하 | `EXPERIMENTAL · local Codex log · not web quota` |

local JSONL token totals는 ChatGPT/Codex 웹 quota와 직접 비교하지 않습니다. export v2의 chart/provider share는 `localActivity`/`local_activity_not_provider_quota`로 라벨링되며, non-comparable experimental Codex local events는 제외합니다.

---

## 4. Codex Limit Hints Connector — 명시 opt-in

Codex Limit Hints Connector는 Codex local JSONL이 아닌 Codex CLI app-server limit-hints RPC를 조회하는 별도 경로입니다.

### 켜졌을 때만 수행하는 작업

- TokenPilot은 Codex credential file의 token 값을 직접 읽지 않음
- 로컬 `codex app-server`에 `jsonrpc` 필드 없는 JSONL `initialize`, `initialized`, `account/rateLimits/read` 순서로 요청
- 인증 처리는 Codex CLI가 담당하며 TokenPilot UI/export/log에는 Codex access token 값을 남기지 않음
- 응답의 primary/secondary rate limit window와 plan label만 사용량 스냅샷에 반영

### 하지 않는 작업

- token 값 저장, 표시, export, log
- browser cookies 읽기
- unrelated Keychain item 읽기
- OAuth refresh token 또는 credential store 전체 표시
- connector가 OFF일 때 auth file 읽기 또는 HTTP 호출

### 실패 상태

| 조건 | 상태 |
|---|---|
| connector OFF | `Codex Limit Hints connector off` |
| app-server auth required | `Codex app-server auth required · run codex login` |
| app-server/RPC unavailable | `Codex app-server limit hints unavailable` |
| 응답 schema 변경 | `Codex app-server limit hints rate limits unavailable` 또는 parse error |

> 이 app-server RPC는 Codex CLI experimental API에 의존하므로 변경될 수 있습니다. public release UX에서는 opt-in beta로 표시해야 합니다.

---

## 5. Grok Build local context metadata

TokenPilot은 `~/.grok/sessions/**/signals.json`에서 Grok Build의 남은 로컬 context metadata만 읽습니다. 이 source는 subscription quota, provider quota, 또는 API billing을 읽거나 추정하지 않습니다.

### 허용 범위와 안전 제한

- 파일명은 정확히 `signals.json`이어야 합니다.
- symlink는 거부합니다.
- 각 파일은 최대 256 KiB까지만 읽습니다.
- 한 번의 scan에서 최대 120개 파일만 처리합니다.
- context 관련 **숫자 필드만** 파싱합니다. 문자열, prompt, response, credential, OAuth 또는 session 내용은 사용하지 않습니다.
- **로컬 컨텍스트 기능**은 `~/.grok/auth.json`과 다른 Grok credential 파일을 읽지 않습니다.

Grok Build local context 값은 provider quota나 API billing과 직접 비교할 수 없으며 export에서도 local context metadata로만 취급합니다.

### 별도: 실험적 / 비공식 OAuth 주간 사용량 (기본 OFF)

로컬 컨텍스트와 **별개**인 기본 OFF EXPERIMENTAL/UNOFFICIAL 기능입니다. 명시적 동의 후에만 고정 경로 `~/.grok/auth.json`에서 선택된 access token과 expiry만 읽고, 고정 weekly billing 요청을 한 번 수행하며, 토큰은 메모리에만 유지하고 표시·로그·저장·진단·export 하지 않습니다. Manual weekly truth가 experimental OAuth presentation보다 우선합니다.

---

## 6. 공통 설정 변경

앱의 Inspector(팝오버의 `설정`)나 고급 설정 창(Inspector → 일반 → `고급 설정 열기`)에서 다음을 조정합니다.

| 설정 | 설명 |
|---|---|
| `claudeStatusFilePath` | Claude statusline JSON 경로 |
| `geminiTelemetryLogPath` | 정확한 Antigravity statusLine JSON 또는 Gemini telemetry log 파일 경로 |
| `CODEX_HOME` | Codex root. 설정되면 `CODEX_HOME/sessions`와 archived sessions 후보에 반영 |
| Codex manual fields | plan, 5h/weekly usage, reset, notes, pasted status |
| Codex limit hints connector toggle | 기본 OFF. 켠 경우에만 로컬 Codex CLI app-server RPC 사용 |

---

## 7. 문제 해결

### `Connect Claude statusline`이 계속 표시

1. statusline JSON 파일이 실제로 생성되는지 확인
2. TokenPilot 설정 경로와 파일 위치가 일치하는지 확인
3. JSON 형식이 유효한지 확인

### `Select Antigravity statusline JSON or legacy Gemini source`가 계속 표시

1. Inspector → 일반 → `고급 설정 열기`의 Setup Guide에서 Antigravity statusLine bridge를 설치했는지 확인
2. `~/Library/Application Support/TokenPilot/antigravity-statusline.json`가 생성되는지 확인
3. legacy source를 쓰는 경우 정확한 `~/.gemini/telemetry.log` 파일이 사용량 이벤트를 포함하는지 확인
4. chat/session JSON, `tmp`, `history` 및 다른 Gemini JSON 파일은 지원하지 않음

### Codex local session 파일을 못 찾는 경우

1. `CODEX_HOME`을 쓰고 있다면 `CODEX_HOME/sessions`가 실제 root인지 확인
2. Hermes/agent 환경에서는 process `HOME`과 실제 macOS home이 다를 수 있음
3. Data Sources scan에서 macOS user-home fallback 후보가 보이는지 확인
4. local JSONL이 있어도 official quota가 아니므로 manual snapshot 또는 Limit Hints Connector opt-in과 구분

### Codex Limit Hints Connector가 low confidence인 경우

1. connector가 켜져 있는지 확인
2. Codex CLI login 상태를 사용자가 직접 확인
3. auth expired 메시지면 Codex login 갱신 후 재시도
4. Codex CLI app-server API 변경 가능성을 감안


### 값이 0 또는 empty로 보이는 경우

- Claude: statusline `context_window.current_usage` 또는 local JSONL usage row 확인
- Gemini/Antigravity: 정확한 허용 파일에 Antigravity `context_window` token metadata 또는 legacy `gemini_cli.api_response` 이벤트가 있는지 확인
- Grok Build: `~/.grok/sessions/**/signals.json`에 숫자 context field가 있는지 확인. 이 값은 quota나 billing이 아님
- Codex: manual snapshot 입력 또는 Limit Hints Connector opt-in 상태 확인
