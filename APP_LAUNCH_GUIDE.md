# TokenPilot 앱 실행 가이드

**상태**: macOS 메뉴바 유틸리티 앱 번들 `build/TokenPilot.app` 기준 가이드  
**업데이트**: 2026-12-22 KST

---

## 1. 앱 위치

```text
<project-root>/build/TokenPilot.app
```

Swift Package 실행 파일 이름은 `TokenMonitor`이지만, 사용자에게 보이는 앱 이름과 번들 이름은 `TokenPilot`입니다.

---

## 2. 실행 전 빌드

```bash
cd <project-root>
source .toolchain/env.sh
./build.sh
```

---

## 3. 실행 방법

### 방법 1: Finder/open으로 앱 번들 실행

```bash
open build/TokenPilot.app
```

### 방법 2: Xcode에서 실행

```bash
open TokenPilot.xcodeproj
```

Xcode에서 scheme `TokenPilot`을 선택한 뒤 `Cmd+R`로 실행합니다.

### 방법 3: 디버그 실행 파일 직접 실행

앱 번들 UI가 아니라 SwiftPM 디버그 실행을 확인할 때만 사용합니다.

```bash
source .toolchain/env.sh
swift build
.build/debug/TokenMonitor
```

---

## 4. 메뉴바에서 확인할 것

- Dock 아이콘이 없어야 합니다. (`LSUIElement=true`)
- 화면 우측 상단 메뉴바에 TokenPilot 항목이 1개 나타나야 합니다.
- 메뉴바 label은 짧은 창의 남은 비율과 리셋까지 남은 시간을 표시합니다. 모양은 Inspector → 메뉴바에서 바꿉니다.

예시:

```text
5h 42%·51m · 7d 76%·1d
```

`MOCK`, `STALE`, `manual`, `est.` 같은 상태는 데이터 출처가 불확실할 때 보조 맥락으로 표시됩니다.

---

## 5. 팝오버 기본 동작

메뉴바 항목을 클릭하면 팝오버가 열립니다.

1. **팝오버** — 가장 빡빡한 한도, 공급자별 한 줄, 오늘 토큰·비용. 행을 누르면 나머지 창과 출처가 펼쳐집니다. ⌘R 새로고침.
2. **Inspector 창** — 팝오버 아래의 `사용량`이나 `설정`, 또는 ⌘,로 엽니다. 사용량, 공급자, 알림, 메뉴바, 일반, 개인정보 페이지가 있습니다.
3. **고급 창** — Inspector → 일반 → 고급에서 엽니다. 예산, 상태줄 설치, 실험 기능, JSON/CSV 내보내기, 히트맵이 있습니다.

---

## 6. 데이터 소스 연결 요약

### Claude Code

- Claude statusline JSON 또는 local JSONL fallback을 사용합니다.
- 권장 statusline 경로: `~/Library/Application Support/TokenPilot/claude-statusline.json`

### Antigravity CLI / 레거시 Gemini CLI

- 기본은 `~/Library/Application Support/TokenPilot/antigravity-statusline.json`에 저장된 Antigravity `statusLine` JSON입니다.
- 기존 `~/.gemini/telemetry.log`와 `~/.gemini/tmp`, `~/.gemini/history` session JSON/JSONL token object는 fallback으로 유지합니다.
- 레거시 telemetry에서는 `gemini_cli.api_response` 이벤트만 사용량으로 집계합니다.

### Codex

- 기본은 manual/estimated + local activity beta입니다.
- local JSONL은 official web quota가 아니며 `EXPERIMENTAL`, `not web quota`, `est.` 맥락으로 표시됩니다.
- Codex Limit Hints Connector는 사용자가 명시적으로 켠 경우에만 로컬 `codex app-server`에 `account/rateLimits/read`를 요청합니다. 이 커넥터는 Codex access token을 읽거나 저장하지 않습니다.
- 별도의 동의형 사용량 조회를 켜면 Codex CLI가 저장한 토큰을 읽습니다. 범위는 `docs/PRIVACY.md`의 "Opt-in usage lookups"에 있습니다.
- token 값은 표시/저장/export/log 하지 않습니다.

---

## 7. 프라이버시 / 네트워크 경계

기본값:

- 외부 네트워크 요청 없음
- browser cookies 읽지 않음
- TokenPilot 외부 Keychain item 읽지 않음
- prompt/response 본문을 꺼내거나 저장하지 않음
- OAuth 토큰과 자격 증명 파일 읽지 않음

사용자가 직접 켠 경우에만 발생하는 외부 동작:

- 저장한 API 키로 하는 잔액·사용량 조회(DeepSeek, MiniMax, Z.ai, OpenRouter)
- 모두 확인을 누를 때의 provider 상태 페이지 조회
- 동의형 사용량 조회(Claude, Codex, Grok, OpenCode Go, Kiro)
- Codex Limit Hints Connector: ChatGPT 비공식 한도 힌트 조회
- Telegram/Discord: 사용자가 저장한 credential로 test/alert message 전송

---

## 8. 문제 해결

### 메뉴바 항목이 보이지 않음

1. 앱이 실행 중인지 확인:
   ```bash
   pgrep -fl 'TokenMonitor|TokenPilot'
   ```
2. 기존 테스트 인스턴스를 종료 후 재실행:
   ```bash
   pkill -f '/TokenPilot.app/Contents/MacOS/TokenMonitor' || true
   open build/TokenPilot.app
   ```

### 앱 번들이 오래된 것 같음

```bash
source .toolchain/env.sh
./build.sh
/usr/libexec/PlistBuddy -c 'Print :CFBundleDisplayName' build/TokenPilot.app/Contents/Info.plist
/usr/libexec/PlistBuddy -c 'Print :LSUIElement' build/TokenPilot.app/Contents/Info.plist
```

기대값:

```text
TokenPilot
true
```

### 데이터가 비어 있음

- Inspector → 공급자에서 `연결 확인`이나 `모두 확인`을 누르고, 필요하면 `폴더 선택…`으로 기록 폴더를 지정합니다.
- 화면만 보고 싶으면 Inspector → 개인정보에서 샘플 보기를 켭니다. `MOCK` 표시가 함께 나옵니다.
- Codex 값은 official quota가 아니라면 manual/estimated/local activity로 표시되는 것이 정상입니다.
- 실제 Telegram/Discord test send는 credential을 저장하고 사용자가 버튼을 눌렀을 때만 수행됩니다.

---

## 9. 수동 QA 체크리스트

앱 실행 후 다음 공개 표면을 직접 확인합니다.

- 메뉴바 label이 `5h`/weekly 남은 숫자를 짧게 표시하는지
- 팝오버 맨 위의 한도와 공급자 행이 같은 값과 출처를 보여주는지
- Inspector → 개인정보가 읽는 것, 동의형 조회, 네트워크 사용을 과장 없이 설명하는지

---

## 10. 종료 / 정리

테스트로 앱을 실행했다면 보고 전 종료합니다.

```bash
pkill -f '/TokenPilot.app/Contents/MacOS/TokenMonitor' || true
```

상시 실행 등록, 배포, push, 외부 메시지 발송은 이 가이드의 범위가 아니며 별도 승인이 필요합니다.
