# PROJECT KNOWLEDGE BASE

**Generated:** 2026-06-04
**Commit:** 8e0de08
**Branch:** main

## OVERVIEW

TokenPilot은 Claude Code, Codex, Gemini CLI 사용량과 한도 힌트를 macOS 메뉴바에서 보여주는 local-first SwiftUI 앱입니다. SwiftPM 패키지 `TokenMonitor`와 XcodeGen 기반 `TokenPilot.xcodeproj`를 함께 유지합니다.

## STRUCTURE

```text
TokenPilot/
├── Package.swift                 # SwiftPM: TokenCore, TokenApp, TokenTests
├── project.yml                   # XcodeGen: TokenCore framework + TokenPilot app
├── build.sh                      # build/TokenPilot.app 번들 생성
├── Sources/
│   ├── TokenCore/                # 모델, 파싱, 집계, 저장, 보안/경로 로직
│   └── TokenApp/                 # SwiftUI 앱, ViewModel, 디자인 시스템, 리소스
├── Tests/                        # TokenCore 중심 XCTest 회귀 테스트
├── Resources/                    # 앱 plist, entitlements, privacy manifest, icon
├── Scripts/                      # 보조 생성 스크립트
└── docs/                         # 배포/검증/상업화 작업 기록
```

## WHERE TO LOOK

| Task | Location | Notes |
|------|----------|-------|
| 앱 시작/메뉴바 | `Sources/TokenApp/TokenMonitorApp.swift` | `@main`, `NSStatusItem`, 폭 420·최대 높이 600 팝오버, Inspector·고급 창 |
| 화면 전환/상태 | `Sources/TokenApp/ViewModels/TokenPilotViewModel.swift` | refresh, settings debounce, keychain, alerts |
| 팝오버 보드 | `Sources/TokenApp/Ledger/LedgerBoardView.swift` | 히어로, 공급자 행, 오늘 스트립. 값과 문장은 `Sources/TokenCore/Ledger/LedgerBoard.swift`가 만든다 |
| Inspector | `Sources/TokenApp/Ledger/LedgerInspector.swift`, `LedgerInspectorPanels.swift` | 사용량·공급자·알림·메뉴바·일반·개인정보 |
| Ledger 색·컨트롤 | `Sources/TokenApp/Ledger/LedgerTokens.swift` | `LedgerPalette`, 시스템 컨트롤 래퍼, 대비 증가·동작 줄이기 |
| Ledger 문구 | `Sources/TokenCore/Ledger/LedgerText.swift` | 언어 5종 표. `Localizable.xcstrings`와 섞지 않는다 |
| 고급 창 | `Sources/TokenApp/Views/` | `HistoryScreen`, `SettingsScreen`, `Components`. `OverviewScreen`은 새 셸에서 열리지 않는다 |
| 고급 창 디자인 토큰 | `Sources/TokenApp/DesignSystem/TokenPilotDesign.swift` | palette, spacing, glass, status colors |
| 도메인 모델 | `Sources/TokenCore/Models/TokenPilotModels.swift` | provider, event, snapshot, settings |
| provider 파싱 | `Sources/TokenCore/Services/DataSourceAdapters.swift` | Claude/Codex/Gemini ingestion hotspot |
| Claude 한도 연결 | `Sources/TokenCore/Services/ClaudeLimitCommand.swift`, `ClaudeLimitCapture.swift` | 사용자가 터미널에 붙여넣는 연결·해제 명령과, 상태줄 JSON에서 허용한 값만 저장하는 `capture`. 이 연결에서 앱은 Claude Code 설정을 열지 않는다(예전 파이썬 브리지는 `StatuslineBridgeInstaller.swift`가 확인한다) |
| 서비스 조립 | `Sources/TokenCore/Services/TokenPilotServices.swift` | settings, mock data, usage store, keychain |
| 경로/권한 | `Sources/TokenCore/Services/DefaultPathResolver.swift`, `SecurityScopedBookmarks.swift` | local source detection and scoped access |
| 메뉴바 문구 | `Sources/TokenCore/Services/MenuBarStatusService.swift` | compact status, risk level, accessibility |
| localization | `Sources/TokenCore/TokenPilotLocalization.swift`, `Sources/TokenApp/Resources/Localizable.xcstrings` | runtime fallback + string catalog |
| tests | `Tests/TokenPilotServicesTests.swift`, `Tests/TokenMonitorTests.swift` | parsing/store contracts and menu-bar/UI copy |
| bundle metadata | `Resources/Info.plist`, `Resources/PrivacyInfo.xcprivacy`, `Resources/TokenPilot.entitlements` | Xcode/build.sh shared inputs |

## CODE MAP

| Symbol | Type | Location | Role |
|--------|------|----------|------|
| `TokenMonitorApp` | `App` | `Sources/TokenApp/TokenMonitorApp.swift` | menu-bar app entry |
| `TokenPilotViewModel` | `@MainActor ObservableObject` | `Sources/TokenApp/ViewModels/TokenPilotViewModel.swift` | app orchestration |
| `LedgerRootView` / `LedgerInspectorView` | views | `Sources/TokenApp/Ledger/` | popover board, Inspector window |
| `LedgerBoard` | model | `Sources/TokenCore/Ledger/LedgerBoard.swift` | what the board shows: windows, order, pace, captions, VoiceOver text |
| `LedgerL10n` | localization | `Sources/TokenCore/Ledger/LedgerText.swift` | Ledger copy in five languages |
| `LedgerPalette` | enum namespace | `Sources/TokenApp/Ledger/LedgerTokens.swift` | Ledger visual language |
| `TokenPilotDesign` | enum namespace | `Sources/TokenApp/DesignSystem/TokenPilotDesign.swift` | visual language of the advanced windows |
| `ProviderSnapshot` / `UsageEvent` / `AppSettings` | models | `Sources/TokenCore/Models/TokenPilotModels.swift` | shared data contracts |
| `UsageStore` | service | `Sources/TokenCore/Services/TokenPilotServices.swift` | adapter refresh and mock fallback |
| `ClaudeStatuslineAdapter` | adapter | `Sources/TokenCore/Services/DataSourceAdapters.swift` | Claude statusline/JSONL parsing |
| `GeminiTelemetryAdapter` | adapter | `Sources/TokenCore/Services/DataSourceAdapters.swift` | Gemini telemetry/session parsing |
| `CodexLocalSessionAdapter` | adapter | `Sources/TokenCore/Services/DataSourceAdapters.swift` | Codex local JSONL parsing |
| `CodexWebUsageAdapter` | adapter | `Sources/TokenCore/Services/DataSourceAdapters.swift` | opt-in Codex limit hints |
| `TokenPilotLocalizer` | localization | `Sources/TokenCore/TokenPilotLocalization.swift` | localized fallback resolver |

## CONVENTIONS

- `TokenApp` may import `TokenCore`; `TokenCore` must stay free of SwiftUI/AppKit UI dependencies.
- SwiftPM product name is `TokenMonitor`; user-facing app/bundle name is `TokenPilot`. Do not “normalize” this split casually.
- The macOS floor is **15.0** (with `#available(macOS 26.0, *)` Liquid Glass enhancement), declared once in `project.yml` (`deploymentTarget.macOS`). `Package.swift` states it as `.macOS("15.0")` — the string form, because the `.v26` enum case is not in this toolchain's PackageDescription — and `build.sh` reads it for `LSMinimumSystemVersion`. A test asserts the two agree; do not add a third place.
- Use `Makefile` targets as the local command surface. `build.sh` is part of the product path, not a disposable helper.
- For design review without screen recording, a DEBUG build renders the Ledger board and every Inspector tab to PNGs and quits: `"$(swift build --build-system native --show-bin-path)/TokenMonitor" --render-ledger build/render [--light] [--scenario claudeOfficialStale] [--language en] [--expanded]`. An unknown scenario or language exits 2 and lists the valid ones. To render one screen through a real window instead, including the legacy History and Settings, set `TOKENPILOT_UI_TESTING=1 TOKENPILOT_DEBUG_SCENARIO=claudeOfficialFresh TOKENPILOT_DEBUG_SCREEN=history TOKENPILOT_DEBUG_LANGUAGE=ko TOKENPILOT_DEBUG_APPEARANCE=dark TOKENPILOT_DEBUG_RENDER_PNG=build/history.png`. Add `TOKENPILOT_DEBUG_INSPECTOR_TAB=usage|providers|alerts|menuBar|general|privacy` to draw that Inspector page instead; it is the only way to see its real switches and pickers, because `--render-ledger` draws stand-ins for them. Both use fixture data only.
- SwiftPM is pinned to the native build system (`--build-system native`) in the `Makefile`, `build.sh` and CI. swiftbuild, the default from Swift 6.4, compiles `Localizable.xcstrings` into `.lproj` folders and drops the file the app reads at runtime. A test keeps the three in agreement.
- Keep `build/`, `.build/`, `DerivedData/`, and generated app bundles out of source edits.
- For user-visible copy, update both localization surfaces when needed: Swift fallback table and `.xcstrings`. Ledger copy is separate: every key goes in all five tables of `LedgerText.swift`, and tests check that they match and that every key is used.
- New provider/source behavior belongs in `TokenCore` first, then the ViewModel/UI wires it in.

## ANTI-PATTERNS (THIS PROJECT)

- Do not read, print, export, log, or document provider credentials, browser cookies, OAuth tokens, API keys, Telegram bot token values, or Discord webhook values.
- Do not present Codex local JSONL activity as official web quota, billing, or exact remaining quota.
- Do not enable Codex app-server limit hints without explicit user opt-in.
- Do not include raw prompts/responses, local source paths, chat IDs, webhooks, or secret values in export payloads.
- Do not make sample/mock data look like real usage; labels such as `MOCK`, `manual`, `est.`, `EXPERIMENTAL`, and `UNOFFICIAL` matter.

## UNIQUE STYLES

- UI is a compact premium macOS utility, not a marketing dashboard.
- Korean UI should use the workspace design guidance: Pretendard preference, JetBrains Mono for numbers, Korean semantic colors when applicable.
- Ledger is neutral ink on an opaque surface: hairlines instead of cards, system controls, colour only for risk and stale values. The brief is `docs/redesign-v2/03-design-ledger.md`. The advanced windows still use `TokenPilotDesign`.
- Menu-bar text is tight and monospaced; preserve `monospacedDigit()` and short status labels.

## COMMANDS

```bash
make build
make build-strict
make test
make bundle
make verify
xcodegen generate
xcodebuild -project TokenPilot.xcodeproj -scheme TokenPilot -configuration Debug -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
```

## NOTES

- `TokenPilotServicesTests.swift` is the largest safety net; provider parsing changes usually need coverage there.
- `TokenPilotViewModel.swift` is intentionally broad orchestration. Prefer moving pure logic into `TokenCore` when adding behavior.
- `DataSourceAdapters.swift` has process spawning, JSON parsing, dedupe, redaction, and forbidden credential-path checks in one file. Read nearby tests before changing it.
- `.github/workflows/ci.yml` mirrors local strict build, tests, Xcode generation/build, bundle creation, and bundle smoke checks.
