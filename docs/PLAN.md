# PLAN — TokenPilot Ledger v2 마감 백로그

- 확정: 2026-12-22 (계획 패스). 기준 커밋 `3df7f06`(Ledger v2 셸), 작성 시 HEAD `e99daa8`, 브랜치 `redesign/ledger-v2`
- 실행: `docs/LOOP.md` 절차로 위에서 아래로, 한 반복에 작업 1개.
- 정렬: (a) 실사용을 막는 버그·미검증 > (b) 사용자 가치 > (c) 정리·문서. 뒤 작업의 검증 수단이 되는 작업만 앞으로 당겼다.
- 사용자 결정이 필요한 것은 작업으로 만들지 않았다. 아래 「게이트 제안」과 `docs/HUMAN_GATES.md`를 본다.

## 마일스톤 요약

| ID | 목표 | 작업 | 완료 판정 |
| --- | --- | --- | --- |
| M1 | 기준선 초록, 갱신이 멈추지 않음, Claude 페이스 표시, 안내 메시지와 창 동작 복구 | 12 | G1 |
| M2 | 보드가 사실만 말함(출처·페이스·컨텍스트·오류), 끊긴 버튼·권한·개인정보 문구 | 9 | G2 |
| M3 | 디자인 정리, 첫 실행 안내, 5개 언어, 접근성 | 15 | G3 |
| M4 | 새 UI 기준 문서와 남은 문구 정리 | 3 | G4 |

## 조사에서 확인한 사실 (2026-12-22, 작업의 근거)

| # | 사실 | 확인 방법 |
| --- | --- | --- |
| F1 | 테스트 990개 중 1개 실패(단언 3건). `docs/LOOP.md`와 `docs/PLAN_PROMPT.md`의 절대 경로가 원인이다. STATUS에 있던 `ScopedBookmarksAgent` 4건 실패는 재현되지 않았다. | `swift test --build-system native` |
| F2 | 추적 중인 `TokenPilot.xcodeproj`가 낡아 빌드가 실패한다(exit 65, `cannot find 'TokenPilotHTTPSession'`). 재생성하면 성공한다. | 임시 사본에서 xcodebuild 2회 |
| F3 | 20초 데드라인은 동기 차단을 끊지 못한다. 데드라인 0.3초에 6초 차단 어댑터를 넣으면 6.01초가 걸린다. `withTaskGroup`이 취소 뒤에도 자식을 기다리기 때문이다. | 임시 패키지 실행 |
| F4 | F3의 실제 사례가 있다. DEBUG CLI `diagnose`가 DeepSeek 어댑터의 키체인 조회(`SecItemCopyMatching`)에서 2시간 넘게 멈춰 있었다. | 스택 샘플 |
| F5 | 실제 Claude 스냅샷에서 만든 관측은 창 길이가 nil이라 경과 눈금·페이스·소진 예상이 나오지 않는다. 디버그 픽스처는 300/10080을 직접 넣어 이 결함을 가린다. | 임시 패키지 실행 |
| F6 | `bannerMessage`를 그리는 곳은 옛 화면 두 곳뿐이다. 새 팝오버·Inspector·legacy History에서는 저장 결과와 오류가 보이지 않는다. | 코드 |
| F7 | 오래된 값은 출처와 무관하게 "provider 보고"로 표시된다(`LedgerBoard.source`). 프로젝트 금지 사항에 해당한다. | 코드 |
| F8 | 리셋까지 버티는 `.steady` 구간에 "리셋 직전 소진 위험"이라고 쓴다. 이 분기는 소진 예상이 리셋보다 늦을 때만 도달한다. | 코드 |
| F9 | Kiro `context-percent`(컨텍스트 창)가 "가장 빡빡한 한도" 후보에 들어간다. 후보 필터가 신선도와 잔여율만 본다. | 코드 |
| F10 | 어댑터 오류 문구 20종 중 고정 문자열 19종이 어느 번역 표에도 없어 영어로 나온다. | 번역 표 대조 |
| F11 | `./build.sh`는 임시 사본에서 ad-hoc 대체 경로로 성공했다. `TOKENPILOT_SIGN_IDENTITY=-`로 부르면 서명 뒤 exit 1로 끝난다. | 임시 사본 실행 |

## 공통 규칙

- **T(필터)** 표기는 `swift test --build-system native --filter <필터>`가 exit 0이고 "Executed N tests, with 0 failures"에서 N이 1 이상이라는 뜻이다. **0건 실행은 실패로 친다.**
- 모든 작업의 공통 수용 기준: `swift build --build-system native -Xswiftc -warnings-as-errors` exit 0, `swift test --build-system native` 실패 0. 작업별 기준은 여기에 더해진다.
- 샌드박스 셸이 `sandbox-exec: Operation not permitted`를 내면 `--disable-sandbox`를 붙인다.
- 테스트 타깃은 TokenCore만 링크한다. 로직은 TokenCore 단위 테스트로, TokenApp 배선은 소스 스캔 테스트(`Tests/LedgerSurfaceTests.swift`, 신규)로 확인한다.
- **검증 명령에 실제 키체인·실데이터를 읽는 실행(`TokenMonitor diagnose` 등)을 쓰지 않는다.** F4처럼 셸이 멈춘다. 차단·키체인 동작은 주입한 스텁으로만 검증한다.
- Swift 파일을 추가·이동·삭제한 작업은 M1-02 이후 `xcodegen generate` 결과를 같은 커밋에 넣는다.
- 렌더 PNG를 눈으로 보는 것은 보조 증거다. 통과 기준으로 쓰지 않는다.
- 기존 테스트를 지우거나 약하게 고치지 않는다. 단언이 가리키는 화면이 바뀌면 같은 강도로 새 위치에 옮긴다.
- 크기: S = 파일 1~2개, M = 3~5개. L은 없다. M보다 커지면 나눠서 이 문서에 ID를 추가한다.

---

## M1 — 기준선과 실사용 결함

### M1-01 문서 기준선을 초록으로 · S
- **목표**: 유일한 테스트 실패(F1)를 없애 루프의 커밋 조건을 충족한다.
- **파일**: `docs/LOOP.md`, `docs/PLAN_PROMPT.md`, `docs/HUMAN_GATES.md`, `docs/STATUS.md`
- **접근**: 두 문서의 절대 경로를 "저장소 루트", "절대 홈 경로" 같은 서술로 바꾼다. 아래 「게이트 제안」 HG-010~013을 `HUMAN_GATES.md` 표로 옮긴다. 테스트의 금지 목록은 건드리지 않는다.
- **수용 기준**: T(`testPublicReleaseDocsDoNotExposePersonalLocalPathsOrCredentialFilenames`). 전체 테스트 실패 0. `rg -c "HG-01[0-3]" docs/HUMAN_GATES.md` → 4.
- **선행**: 없음 · **위험**: 이 테스트는 문서에 금지 조각을 인용만 해도 실패한다.

### M1-02 Xcode 프로젝트 재생성과 누락 방지 테스트 · S
- **목표**: 저장소의 Xcode 프로젝트가 그대로 빌드되고, 다시 낡으면 테스트가 잡게 한다(F2).
- **파일**: `TokenPilot.xcodeproj/project.pbxproj`, `Tests/XcodeProjectMembershipTests.swift`(신규)
- **접근**: 먼저 `Sources/`의 모든 `.swift` 파일명이 pbxproj에 있는지 보는 테스트를 써서 실패를 확인한다. 그다음 `xcodegen generate`를 실행한다. `project.yml`은 바꾸지 않는다.
- **수용 기준**: T(`XcodeProjectMembershipTests`). `xcodebuild -project TokenPilot.xcodeproj -scheme TokenPilot -configuration Debug -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build` → `BUILD SUCCEEDED`.
- **선행**: M1-01 · **위험**: CI와 로컬의 xcodegen 버전이 다르면 diff가 흔들린다(확인 시점에는 둘 다 2.45.4).

### M1-03 차단된 어댑터가 갱신을 붙잡지 못하게 · M
- **목표**: 어댑터가 취소에 응답하지 않아도 데드라인에 갱신이 끝난다(F3).
- **파일**: `Sources/TokenCore/Services/TokenPilotServices.swift`, `Tests/RefreshDeadlineTests.swift`
- **접근**: `refreshAdapterWithDeadline`의 `withTaskGroup`을 비구조화 Task와 한 번만 재개되는 continuation의 경쟁으로 바꾼다. 타이머도 Task로 둔다(디스패치 타이머로 바꿔도 재개할 스레드가 없으면 똑같이 못 돌아 이점이 없다. 풀 고갈은 M1-04·05가 막는다). 바깥 취소는 `withTaskCancellationHandler`로 전달하고, 늦은 결과는 버린다.
- **수용 기준**: T(`RefreshDeadlineTests`)에 `testABlockedSynchronousAdapterDoesNotHoldTheRefresh`를 추가한다. 데드라인 0.3초에 3초 동기 차단 스텁을 넣고 경과 1.5초 미만, `refreshTimeout` 오류 존재, 다른 공급자 스냅샷 존재를 단언한다. 기존 3건도 통과.
- **선행**: M1-01 · **위험**: 이 작업만 하면 갱신마다 차단 스레드가 쌓인다. M1-04를 바로 이어서 한다. 기존 취소 결과(`refreshCancelled`)의 의미를 유지한다.

### M1-04 아직 막혀 있는 어댑터를 다시 시작하지 않기 · M
- **목표**: 이전 갱신에서 돌아오지 않은 어댑터를 중복 실행하지 않는다.
- **파일**: `Sources/TokenCore/Services/TokenPilotServices.swift`, `Tests/RefreshDeadlineTests.swift`
- **접근**: `UsageStore`에 공급자별 진행 중 표시를 두고, 진행 중이면 새 호출 없이 바로 `.timedOut`으로 처리한다. 표시는 어댑터가 실제로 끝날 때만 지운다.
- **수용 기준**: T(`RefreshDeadlineTests/testAStillBlockedAdapterIsNotStartedAgain`). 차단 중 두 번째 갱신에서 호출 횟수 1, 차단이 풀린 뒤 세 번째 갱신에서 2.
- **선행**: M1-03 · **위험**: 표시를 못 지우면 그 공급자가 영구히 멈춘다. 해제 경로를 위 테스트로 고정한다.

### M1-05 키체인 승인 창을 실행당 한 번만 · M
- **목표(변경됨)**: 처음 계획은 "백그라운드 갱신이 승인 창을 띄우지 않는다"였다. 2026-12-22 구현 중 폐기되지 않은 API로는 할 수 없다고 판단해, 같은 키를 앱 실행당 한 번만 묻는 것으로 줄였다.
- **근거**: Apple이 공개한 Security 소스(`libsecurity_keychain`의 `SecItem.cpp`, `Globals.cpp`)를 읽었다. 파일 기반 로그인 키체인 경로에는 `kSecUseAuthenticationContext`를 처리하는 코드가 없고, 승인 창 여부는 프로세스 전역 스위치(`SecKeychainSetUserInteractionAllowed`, macOS 10.10에서 폐기)만 본다. 공개 소스 기준이며 이 Mac의 macOS에서 실기로 확인하지는 않았다.
- **파일**: `TokenPilotServices.swift`(`RememberingKeychainBackend`, `KeychainService`), `DataSourceAdapters.swift`, `BenchmarkAdapters.swift`, `DataSourceConnectionService.swift`, `TokenPilotViewModel.swift`, `Tests/KeychainInteractionTests.swift`(신규)
- **접근**: 읽은 값과 사용자의 거부를 앱 종료까지 메모리에만 기억한다. 저장·삭제하면 잊는다. 저장 여부 표시는 값을 읽지 않는 조회로 바꾼다. 거부한 뒤에는 사용자가 연결 확인이나 알림 테스트를 누를 때만 다시 묻는다. 읽지 못한 키는 "키 필요"가 아니라 오류 코드 `keychainReadFailed`로 알린다.
- **수용 기준**: T(`KeychainInteractionTests`). 스파이 백엔드로 반복 읽기와 거부 뒤 읽기가 1회임을, 교체·삭제한 키가 다시 쓰이지 않음을, 저장 여부 확인이 읽기 0회임을, 네 어댑터의 읽기 실패가 위 오류 코드가 됨을 단언한다.
- **선행**: M1-04 · **남은 위험**: 실행마다 키별로 첫 승인 창은 뜬다. 없애려면 업데이트 뒤에도 유지되는 서명이 필요하다. 실기는 HG-001 6번.

### M1-06 Ledger 파생 로직과 문구 표를 TokenCore로 · M
- **목표**: 보드 계산을 단위 테스트할 수 있게 한다. 동작은 바꾸지 않는다.
- **파일**: `Sources/TokenApp/Ledger/LedgerBoard.swift`와 `LedgerText.swift` → `Sources/TokenCore/Ledger/`, `Tests/LedgerBoardTests.swift`(신규), `docs/LOOP.md`(문구 파일 경로)
- **접근**: 두 파일은 Foundation과 TokenCore만 쓰므로 함께 옮기고 필요한 타입만 `public`으로 연다. 같은 공급자 스냅샷이 둘이면 크래시하는 `Dictionary(uniqueKeysWithValues:)`는 병합 방식으로 바꾼다.
- **수용 기준**: T(`LedgerBoardTests`). 바인딩 우선순위 4단계, 공급자 정렬, `elapsedFraction` 경계(0·1·범위 밖 nil), 중복 스냅샷 무크래시, ko/en 키 집합 일치. `rg -l "import (SwiftUI|AppKit)" Sources/TokenCore` 결과 없음. `TokenMonitor --render-ledger <dir>` 8개 파일.
- **선행**: M1-02 · **위험**: `public` 누락으로 인한 컴파일 오류가 많을 수 있다. 문구나 계산 수정은 섞지 않는다.

### M1-07 Claude 창에 경과 눈금과 페이스 표시 · M
- **목표**: 실제 Claude 데이터에서 눈금·페이스·소진 예상이 나온다(F5).
- **파일**: `Sources/TokenCore/Ledger/LedgerBoard.swift`, `CapacityPaceService.swift`, `Tests/LedgerBoardTests.swift`
- **접근**: 시리즈 ID는 알림 규칙의 정체성이므로 바꾸지 않는다. 시리즈 계약 표가 이미 정해 둔 길이(Claude `five-hour` 300분, `seven-day` 10080분)를 읽기 전용 `nominalDurationMinutes`로 꺼내 보드와 페이스 서비스가 쓴다. 저장되는 `durationMinutes`는 그대로 nil이다.
- **수용 기준**: T(`LedgerBoardTests/testRealClaudeSnapshotGetsElapsedAndPace`). 픽스처 시리즈가 아니라 `CapacityObservationFactory`가 만든 관측을 쓴다. 58% 사용·51분 뒤 리셋이면 창 길이 300, 경과 0.83±0.01, 페이스 non-nil. 시리즈 `canonicalID`가 변경 전과 같은지도 단언한다.
- **선행**: M1-06 · **위험**: 창 길이를 모르는 공급자(Kiro·JetBrains·MiniMax·Z.ai·OpenRouter)는 추측해 넣지 않고 nil로 둔다.

### M1-08 안내·오류 배너를 새 화면에 · M
- **목표**: 저장 결과, 연결 확인, 알림 테스트, 단축키 충돌 메시지가 보인다(F6).
- **파일**: `LedgerBoardView.swift`, `LedgerInspector.swift`, `TokenMonitorApp.swift`(legacy History 루트), `Tests/LedgerSurfaceTests.swift`(신규)
- **접근**: `LedgerBanner` 뷰 하나를 만들어 세 곳에 넣는다. 문제/정보 구분은 `bannerIsProblem`, 닫기는 `bannerMessage = nil`. 기존 `SettingsSidebarWindow`의 배너 동작을 따른다.
- **수용 기준**: T(`LedgerSurfaceTests/testEveryWindowRootDrawsTheBanner`). 세 루트 소스에 `LedgerBanner(`가 있고 닫기 경로가 있는지 단언한다.
- **선행**: M1-06 · **위험**: 팝오버 높이가 고정이라 긴 문구가 목록을 밀 수 있다. 줄 수를 제한하고 전체 문구는 도움말로 둔다.

### M1-09 보드 가운데의 빈 버튼 제거 · S
- **목표**: ⌘R·⌘,용 숨은 버튼이 회색 알약으로 보이거나 클릭되지 않는다.
- **파일**: `LedgerBoardView.swift`, `Tests/LedgerSurfaceTests.swift`
- **접근**: `hiddenShortcuts`에 옛 루트처럼 0 크기 프레임과 `.hidden()`을 적용한다.
- **수용 기준**: T(`LedgerSurfaceTests/testShortcutButtonsAreInvisible`). `hiddenShortcuts` 본문에 `.frame(width: 0, height: 0)`와 `.hidden()`이 있는지 단언한다.
- **선행**: M1-08 · **위험**: 숨긴 뒤 단축키가 계속 듣는지는 HG-001에서 확인한다.

### M1-10 창을 여는 경로를 확정적으로 · M
- **목표**: 팝오버는 열 때마다 신선도를 확인하고, Inspector는 다시 열어도 상태를 유지하며, ⌘,는 빈 창을 열지 않는다.
- **파일**: `TokenMonitorApp.swift`, `LedgerInspector.swift`, `Tests/LedgerSurfaceTests.swift`
- **접근**: 갱신 확인을 `.onAppear`에서 `togglePopover(using:)`로 옮긴다(기존 테스트가 요구하는 호출 표현은 유지). Inspector 재오픈 때 `contentViewController`를 교체하지 말고 선택 탭만 전달한다. 앱 설정 명령을 `CommandGroup(replacing: .appSettings)`로 Inspector에 연결한다.
- **수용 기준**: T(`LedgerSurfaceTests/testWindowsOpenDeterministically`)로 세 배선을 단언한다. T(`TokenMonitorTests`) 실패 0.
- **선행**: M1-08 · **위험**: **확인 필요** — 세 증상은 코드에서 추론했고 실기에서 보지 못했다. 실제 동작은 HG-001로 확인한다.

### M1-11 Inspector에서 저장한 DeepSeek 키의 상태 표시 · S
- **목표**: 새 설정에서 DeepSeek 키를 저장·삭제하면 표시와 삭제 버튼이 바로 바뀐다.
- **파일**: `Sources/TokenApp/ViewModels/TokenPilotViewModel.swift`, `Tests/LedgerSurfaceTests.swift`
- **접근**: M1-03 보안 점검 중 발견했다. Inspector가 부르는 `saveAPIKey(for:)`·`deleteAPIKey(for:)`는 DeepSeek에서 `default: break`라 저장 표시를 갱신하지 않는다. DeepSeek이면 기존 `saveDeepSeekAPIKey()`·`deleteDeepSeekAPIKey()`로 넘긴다. 같은 표시 문제가 하나 더 있다(M1-05 점검에서 발견): MiniMax·Z.ai·OpenRouter는 키가 저장돼 있으면 읽기에 실패해도 연결 상태가 `.connected`다. 마지막 갱신이 `keychainReadFailed`면 연결됨으로 보이지 않게 한다.
- **수용 기준**: T(`LedgerSurfaceTests/testDeepSeekKeysTakeTheirOwnPath`). 두 함수 본문이 DeepSeek을 전용 함수로 넘기는지, `keychainReadFailed`인 공급자가 연결됨으로 표시되지 않는지 단언한다.
- **선행**: M1-08 · **위험**: 실제 저장은 키체인이 필요해 HG-001 5번에서 확인한다.

### M1-12 연결 확인이 자기 갱신 결과를 보여 주게 · S
- **목표**: "연결 확인"을 누르면 누른 뒤에 한 갱신의 결과가 나온다. legacy 설정에서 키를 읽지 못한 공급자에 "감지됨"이 붙지 않는다.
- **파일**: `Sources/TokenApp/ViewModels/TokenPilotViewModel.swift`, `Tests/LedgerSurfaceTests.swift`(대기 로직을 TokenCore로 옮기면 그 파일과 단위 테스트)
- **접근**: G1 보안 점검 중 발견했다. 갱신이 도는 중이면 `refresh()`는 다음 갱신을 예약만 하고 바로 돌아온다. 그래서 확인 결과가 이전 갱신의 키체인 오류를 보여 줄 수 있다. 확인할 때는 예약된 갱신이 끝날 때까지 기다린다. 다른 호출자(타이머, 팝오버)는 지금처럼 기다리지 않는다. `sourceDetailText(_:)`는 MiniMax·Z.ai·OpenRouter에서 "감지됨 · 로컬 소스" 대신 키가 저장돼 있는지를 보여 준다(폴더가 아니라 키를 읽는 공급자다).
- **수용 기준**: 갱신 중에 확인을 요청하면 두 번째 갱신이 끝난 뒤 돌아오는 것을 동작 테스트로 확인한다(순수 타입으로 옮길 수 없으면 소스 단언으로 대신하고 이유를 STATUS에 적는다). T(`LedgerSurfaceTests`)와 T(`TokenMonitorTests`) 실패 0.
- **선행**: M1-11 · **위험**: 키체인 승인 창이 떠 있으면 확인도 어댑터 제한 시간(20초)까지 기다린다.

### G1 — M1 완료 판정
```bash
swift build --build-system native -Xswiftc -warnings-as-errors
swift test --build-system native                       # 실패 0, 실행 수 990 초과
xcodegen generate && git diff --exit-code -- TokenPilot.xcodeproj
xcodebuild -project TokenPilot.xcodeproj -scheme TokenPilot -configuration Debug \
  -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
TOKENPILOT_SIGN_IDENTITY=none ./build.sh               # 키체인 승인 창 없이 ad-hoc 서명
test -f build/TokenPilot.app/Contents/Resources/TokenMonitor_TokenApp.bundle/Localizable.xcstrings
test -f build/TokenPilot.app/Contents/Resources/PrivacyInfo.xcprivacy
codesign --verify --deep build/TokenPilot.app
D="$(mktemp -d)"; B="$(swift build --build-system native --show-bin-path)/TokenMonitor"
"$B" --render-ledger "$D" && "$B" --render-ledger "$D" --light && ls "$D" | wc -l   # 16
gitleaks dir . --redact --no-banner                    # 0건
```
모두 exit 0이면 M1은 코드 완료다. 실기 확인(HG-001)은 별도이며, 거기서 나온 버그는 M1-13부터 번호를 붙여 M2보다 먼저 처리한다.

---

## M2 — 보드가 사실만 말하게

### M2-01 오래된 값의 출처를 바르게 표시 · S
- **목표**: 수동·실험·로컬 값이 오래돼도 "provider 보고"로 바뀌지 않는다(F7).
- **파일**: `Sources/TokenCore/Ledger/LedgerBoard.swift`, `Tests/LedgerBoardTests.swift`
- **접근**: `.staleEvidence`일 때 관측의 authority와 stability로 출처를 정한다. 신선도 표시는 따로 유지한다.
- **수용 기준**: T(`LedgerBoardTests/testStaleWindowsKeepTheirRealSource`). userEntered→manual, localDerived→localActivity, experimentalTransport→experimental, compatibilityBridge→bridge, providerReported+supported→providerReported.
- **선행**: M1-06 · **위험**: 낮음.

### M2-02 페이스 문구를 계산과 일치시키기 · S
- **목표**: 리셋까지 버티는 창에 소진 경고를 쓰지 않는다(F8).
- **파일**: `LedgerBoard.swift`, `LedgerText.swift`, `Tests/LedgerBoardTests.swift`
- **접근**: 위험 문장과 칩은 소진 예상이 리셋보다 빠를 때만 쓴다. `.steady`는 "리셋까지 버팀" 쪽으로 옮기고 "(추정)" 표기는 유지한다.
- **수용 기준**: T(`LedgerBoardTests/testPaceCopyMatchesTheProjection`). 소비 비율 0.3·0.7·1.2 세 경우의 문장 키와 칩을 단언하고, 비율 1 미만에서 위험 키가 나오지 않음을 확인한다.
- **선행**: M1-07 · **위험**: 안 쓰게 된 문구 키는 M4-03에서 정리한다.

### M2-03 컨텍스트 창과 믿기 어려운 페이스 제외 · S
- **목표**: 히어로는 한도만 고르고, 오래된 값으로 소진 시각을 만들지 않는다(F9).
- **파일**: `LedgerBoard.swift`, `CapacityPaceService.swift`, `Tests/LedgerBoardTests.swift`
- **접근**: 시리즈 종류가 `.context`인 창을 바인딩 후보와 공급자 정렬에서 빼고 상세에만 남긴다. fresh가 아닌 창의 페이스는 nil로 둔다. 창이 막 시작됐을 때의 추정도 쓰지 않는다(M1-07에서 발견): 주간 창 1시간째에 1%를 쓰면 "4일 후 소진"으로 계산돼, 40% 남은 5시간 창을 밀어내고 히어로가 된다. `CapacityPaceService`의 최소 경과가 창 길이와 무관하게 5분이라서다. 최소 경과를 5분과 창 길이의 5% 중 큰 값으로 올린다(5시간 창 15분, 주간 창 8.4시간).
- **수용 기준**: T(`LedgerBoardTests/testContextWindowsNeverBecomeTheBindingLimit`)에서 Kiro 컨텍스트 95%와 Codex 64%면 바인딩은 Codex, 컨텍스트만 있으면 nil. T(`LedgerBoardTests/testStaleWindowsHaveNoPace`). T(`LedgerBoardTests/testAWindowThatJustStartedHasNoPace`)에서 위 재현 조건의 바인딩은 5시간 창이다.
- **선행**: M1-06 · **위험**: 컨텍스트만 있는 공급자 행이 "값 없음"으로 보이지 않게 한다.

### M2-04 디버그 렌더에 시나리오·언어 선택 · M
- **목표**: 이후 화면 작업을 오래된 값·빈 상태·다른 언어로 렌더할 수 있다.
- **파일**: `LedgerDebugRender.swift`, `TokenMonitorApp.swift`, `AGENTS.md`
- **접근**: `--render-ledger`에 `--scenario`, `--language`, `--expanded`를 추가한다. 기본값과 파일 이름은 그대로 둔다. `TOKENPILOT_DEBUG_RENDER_PNG`가 옛 루트 대신 `LedgerRootView`를 그리게 한다(이 경로를 고정하는 테스트는 없다).
- **수용 기준**: `--render-ledger <dir> --scenario claudeOfficialStale --language en` exit 0에 파일 8개. 없는 시나리오 이름이면 exit 0이 아니다. 옵션 없이 실행하면 기존과 같은 파일 이름 8개.
- **선행**: M1-06 · **위험**: 픽스처만 쓴다. 실데이터 경로를 열지 않는다.

### M2-05 펼친 행에 필요한 정보를 모두 · M
- **목표**: 가장 빡빡한 창의 페이스·소진 예상, 모든 창의 미사용 힌트, 값과 함께 난 오류가 펼친 행에 보인다.
- **파일**: `LedgerBoard.swift`, `LedgerBoardView.swift`, `Tests/LedgerBoardTests.swift`
- **접근**: 상세 항목 목록을 TokenCore의 계산 속성으로 만든다. 지금은 첫 창이 상세에서 빠지고, 미사용 힌트는 첫 창에만 적용되며, 값이 있으면 오류가 숨는다.
- **수용 기준**: T(`LedgerBoardTests/testExpandedDetailCoversEveryWindow`). 5h·7d 두 창이면 상세 2건, 7d가 첫 창이 아니어도 힌트 true, 값과 오류가 함께 있으면 둘 다 존재.
- **선행**: M2-02, M2-03 · **위험**: 히어로와 중복돼 길어질 수 있다. 히어로가 이미 보인 문장은 상세에서 한 번만 쓴다.

### M2-06 오류 문구 현지화 · S
- **목표**: 시간 초과 같은 공급자 오류가 사용자 언어로 나온다(F10).
- **파일**: `TokenPilotLocalization.swift`, `Localizable.xcstrings`, `LedgerBoard.swift`, `Tests/LocalizationSurfaceTests.swift`
- **접근**: 고정 문자열 19종을 두 번역 표에 5개 언어로 넣고, 보드가 `TokenPilotLocalizer`를 거치게 한다. 보간 문자열 1종은 형식 키로 바꾼다.
- **수용 기준**: T(`LocalizationSurfaceTests/testEveryRedactedRefreshErrorIsTranslated`). `Sources/TokenCore`의 `redactedMessage` 리터럴을 모아 ko·ja·zh-Hans·zh-Hant 번역이 모두 있는지 단언한다.
- **선행**: M1-06 · **위험**: 두 표의 값이 다르면 기존 일치 테스트가 실패한다.

### M2-07 legacy History의 죽은 버튼 연결 · S
- **목표**: History 창의 진단·설정 버튼이 실제 창을 연다.
- **파일**: `TokenPilotViewModel.swift`, `HistoryScreen.swift`, `Tests/LedgerSurfaceTests.swift`
- **접근**: `openProviderDiagnostics()`와 `HistoryScreen`의 설정 이동이 `selectedScreen` 변경에 더해 `onOpenLegacySettings`를 부르게 한다. 기존 스캔 테스트가 고정한 호출 표현은 유지한다.
- **수용 기준**: T(`LedgerSurfaceTests/testHistoryActionsOpenAWindow`). T(`TokenMonitorTests`) 실패 0.
- **선행**: M1-10 · **위험**: 낮음.

### M2-08 Inspector에서 알림 권한 요청 · M
- **목표**: 새 화면만 쓰는 사용자도 macOS 알림 권한을 허용할 수 있다.
- **파일**: `LedgerInspectorPanels.swift`, `LedgerText.swift`, `Tests/LedgerSurfaceTests.swift`
- **접근**: 알림 패널에 권한 상태 행을 넣는다. 미요청이면 요청 버튼, 거부면 시스템 설정 안내를 보인다. 요청은 지금 legacy 설정에서만 부르는 `requestNotificationPermission()`을 쓴다.
- **수용 기준**: T(`LedgerSurfaceTests/testAlertsPanelCanRequestNotificationPermission`)로 호출과 세 상태 분기를 단언한다.
- **선행**: M1-08 · **위험**: 실제 권한 창은 번들 앱에서만 뜬다. HG-001에서 확인한다.

### M2-09 개인정보 문구를 실제 동작과 맞추기 · S
- **목표**: "OAuth 토큰·자격증명 파일을 읽지 않는다"는 단정을 현재 동작대로 고친다.
- **파일**: `LedgerText.swift`, `docs/PRIVACY.md`, `Tests/LedgerBoardTests.swift`
- **접근**: 기본값은 읽지 않음, 사용자가 동의한 실험 기능(Claude·Codex 사용량, Grok 요금제·주간)만 해당 CLI의 토큰을 메모리에서 쓴다고 적는다. 프로브 코드는 건드리지 않는다. `PRIVACY.md`는 지금 Grok 주간만 예외로 적고 있다.
- **수용 기준**: T(`LedgerBoardTests/testPrivacyCopyDisclosesOptInProbes`). ko/en 문구에 동의 조건과 Claude·Codex·Grok이 모두 있는지, `docs/PRIVACY.md`에도 셋이 있는지 단언한다.
- **선행**: M1-06 · **위험**: 프로브 유지 여부는 HG-013이다. 제거로 결정되면 문구를 다시 고친다.

### G2 — M2 완료 판정
G1 명령 전부 통과에 더해 T(`LedgerBoardTests`), T(`LedgerSurfaceTests`), T(`LocalizationSurfaceTests`), `--render-ledger <dir> --scenario claudeOfficialStale --language en` exit 0.

---

## M3 — 사용자 가치·번역·접근성

실행 순서: M3-10 → 02 → 03 → 11 → 12 → 13 → 15 → 14 → 01 → 04 → 05 → 06 → 07 → 08 → 09. 화면 모양과 문구를 먼저 확정하고 번역한다.
기준은 새 스타일이 아니라 `docs/redesign-v2/03-design-ledger.md`다. 지금 화면이 브리프에서 벗어난 부분을 되돌린다.

### M3-01 첫 실행 안내 · M
- **목표**: 연결된 데이터가 없으면 "값 없음" 행 대신 안내 카드와 공급자 설정 버튼을 보인다(디자인 3절).
- **파일**: `LedgerBoard.swift`, `LedgerBoardView.swift`, `LedgerText.swift`, `Tests/LedgerBoardTests.swift`
- **접근**: 어댑터가 빈 스냅샷도 항상 돌려줘 지금의 `isEmpty`는 사실상 참이 되지 않는다. 창·오늘 사용량·오류가 모두 없는지를 보는 `needsSetup`을 TokenCore에 둔다.
- **수용 기준**: T(`LedgerBoardTests/testNeedsSetupOnlyWithoutAnyRealValue`). 빈 스냅샷만 → true, 오늘 토큰 1건 → false, 오류만 → false. `--scenario empty` 렌더 exit 0.
- **선행**: M2-04 · **위험**: 오류를 첫 실행으로 오인해 숨기지 않는다.

### M3-02 접힌 행을 표의 한 줄로 · M
- **목표**: 펼치지 않아도 공급자별 두 창을 함께 읽는다. 카드가 아니라 헤어라인으로 나뉜 표다(브리프 4절의 46px 행).
- **파일**: `LedgerBoard.swift`, `LedgerBoardView.swift`, `LedgerTokens.swift`, 테스트 2종
- **접근**: 접힌 행에 보일 창(가장 빡빡한 창과 다음 창)을 TokenCore에서 고르고, 창마다 폭이 같은 칸에 이름·값·가는 바를 넣어 열을 맞춘다. 이름 아래 보조 줄에 리셋 시각을 두고, 빨리 소진 중일 때만 그 줄이 경고 문구로 바뀐다. "여유" 칩은 없앤다.
- **수용 기준**: T(`LedgerBoardTests/testCollapsedRowPicksTwoWindows`). 창 3개→2개, 1개→1개, 컨텍스트 창 제외. T(`LedgerSurfaceTests/testTheProviderListIsATable`)로 행 높이 토큰을 쓰고 목록이 `LedgerPanel` 안에 없는지 단언한다.
- **선행**: M3-10 · **위험**: 긴 언어에서 잘릴 수 있다. ko·en 렌더로 보조 확인한다.

### M3-03 오늘 스트립을 스크롤 밖에 고정 · S
- **목표**: 공급자가 많아도 오늘 토큰·비용이 항상 보인다.
- **파일**: `LedgerBoardView.swift`, `Tests/LedgerSurfaceTests.swift`
- **접근**: 스트립을 스크롤 컨테이너에서 꺼내 푸터 바로 위에 둔다. 헤드리스 렌더 경로도 같은 구조를 쓴다.
- **수용 기준**: T(`LedgerSurfaceTests/testTodayStripSitsOutsideTheScrollView`). 기본 렌더 파일 8개.
- **선행**: M3-02 · **위험**: 목록 영역이 줄어든다.

### M3-04 남은 영어 라벨과 요일 현지화 · S
- **목표**: 한국어 화면에 섞인 영어 요일과 라벨을 없앤다.
- **파일**: `LedgerInspectorPanels.swift`, `LedgerBoard.swift`, `LedgerText.swift`, `Tests/LedgerBoardTests.swift`
- **접근**: 요일은 기존 `LocalizedDateLabels.weekday`를 쓴다. 창 이름(Balance·Credits·Context 등)과 패널의 고정 영어(Test, Bot token, Chat ID, Webhook URL, Shortcut)를 문구 표로 옮긴다.
- **수용 기준**: T(`LedgerBoardTests/testWindowLabelsAreLocalized`). T(`LedgerSurfaceTests/testPanelsHaveNoHardcodedEnglish`)로 위 목록이 패널에 리터럴로 남지 않았는지 단언한다.
- **선행**: M1-06 · **위험**: 5h·7d 같은 단위 표기는 그대로 둔다.

### M3-05 샘플 데이터 토글과 기록 시작 안내 · S
- **목표**: 샘플 미리보기를 새 설정에서 켤 수 있고, 사용량 패널이 기록 시작일을 알려준다.
- **파일**: `LedgerInspectorPanels.swift`, `LedgerText.swift`, `Tests/LedgerSurfaceTests.swift`
- **접근**: `showMockDataWhenDisconnected` 토글을 개인정보 패널에 둔다(심사 안내가 가리키는 기능인데 지금은 legacy 설정에만 있다). 이미 있는 `usage.coverage` 문구를 사용량 패널에 연결한다.
- **수용 기준**: T(`LedgerSurfaceTests/testInspectorExposesSampleDataAndCoverage`). 보드 헤더의 `MOCK` 표시가 유지되는지도 단언한다.
- **선행**: M1-08 · **위험**: 샘플 값이 실제처럼 보이면 안 된다.

### M3-06 새 문구 일본어 번역 · M
- **목표**: Ledger 문구 전체가 일본어로 나온다.
- **파일**: `LedgerText.swift`, `Tests/LedgerBoardTests.swift`
- **접근**: ko/en 표와 같은 키로 ja 표를 추가하고 폴백 순서를 고친다. 용어는 기존 카탈로그의 일본어를 따른다.
- **수용 기준**: T(`LedgerBoardTests/testJapaneseTableIsComplete`). 키 집합이 en과 같고, 형식 지정자 개수가 일치하며, 빈 값이 없다.
- **선행**: M3-01, M3-04, M3-05 · **위험**: 원어민 검수가 아니다. 결과 보고에 기계 번역임을 적는다.

### M3-07 새 문구 중국어 번역(간체·번체) · M
- **목표**: Ledger 문구 전체가 zh-Hans와 zh-Hant로 나온다.
- **파일**: `LedgerText.swift`, `Tests/LedgerBoardTests.swift`
- **접근**: M3-06과 같은 방식. 번체는 간체 변환이 아니라 기존 번체 카탈로그 용어를 따른다.
- **수용 기준**: T(`LedgerBoardTests/testChineseTablesAreComplete`). 두 표 모두 M3-06과 같은 조건.
- **선행**: M3-06 · **위험**: M3-06과 같다.

### M3-08 VoiceOver 라벨 · M
- **목표**: 토글·행·히어로가 이름, 값, 리셋 시각을 읽는다.
- **파일**: `LedgerTokens.swift`, `LedgerBoardView.swift`, `LedgerInspectorPanels.swift`, `LedgerBoard.swift`, 테스트 2종
- **접근**: 스위치 라벨을 필수 인자로 바꾼다(지금은 알림·메뉴바 토글의 라벨이 빈 문자열). 행 라벨 문장은 TokenCore에서 만들고 리셋과 출처를 포함한다. 히어로는 한 그룹으로 묶는다.
- **수용 기준**: T(`LedgerBoardTests/testRowAccessibilityLabelIncludesReset`). T(`LedgerSurfaceTests/testSwitchesRequireALabel`)로 `help ?? ""` 라벨이 없는지 단언한다.
- **선행**: M3-02 · **위험**: 실제 읽기 순서는 HG-001 확인표에서 본다.

### M3-09 동작 줄이기와 대비 증가 반영 · S
- **목표**: 시스템 접근성 설정이 새 화면에도 적용된다.
- **파일**: `LedgerTokens.swift`, `LedgerBoardView.swift`, `Tests/LedgerSurfaceTests.swift`
- **접근**: 새로고침 회전을 동작 줄이기에서 끄고, `LedgerPalette`에 대비 증가용 텍스트·구분선 값을 둔다. 기존 디버그 접근성 오버라이드 환경값을 함께 읽는다.
- **수용 기준**: T(`LedgerSurfaceTests/testLedgerHonoursReduceMotionAndContrast`).
- **선행**: M3-08 · **위험**: 기본 대비의 색은 바꾸지 않는다.

### M3-10 색과 숫자 글꼴을 브리프대로 · S
- **목표**: 정상일 때는 색이 없다. 색은 위험·오래됨에만 쓴다(사용자 요청 2026-12-22: "AI가 만든 것 같지 않게").
- **파일**: `LedgerTokens.swift`, `LedgerBoardView.swift`, `LedgerInspector.swift`, `LedgerInspectorPanels.swift`, `Tests/LedgerSurfaceTests.swift`, `docs/redesign-v2/03-design-ledger.md`
- **접근**: `risk(.normal)`이 하늘색을 돌려줘 정상 숫자·바·칩이 모두 파랗던 것이 가장 큰 원인이다. 본문색으로 바꾼다. 남색 배경은 무채색으로, 선택 표시는 사용자의 macOS 강조색으로 바꾼다. 숫자는 SF Mono 대신 시스템 글꼴의 고정폭 숫자를 쓴다.
- **수용 기준**: T(`LedgerSurfaceTests/testHealthyWindowsHaveNoColour`), T(`LedgerSurfaceTests/testPaletteIsNeutralAndReadable`)로 회색 토큰이 무채색이고 본문·보조·흐린 글자의 대비가 4.5:1 이상인지 색상값으로 계산한다.
- **선행**: 없음 · **위험**: 경고·위험 색은 유지한다.

### M3-11 히어로를 카드 틀에서 눈금으로 · M
- **목표**: "작은 라벨 + 큰 숫자 + 바" 카드 대신, 창의 시간 단위가 보이는 눈금으로 남은 양을 보인다.
- **파일**: `LedgerBoard.swift`, `LedgerBoardView.swift`, `LedgerTokens.swift`, `LedgerText.swift`, 테스트 2종
- **접근**: 테두리 카드와 숫자 위 라벨을 없애고 숫자·창 이름·리셋을 한 줄 구성으로 놓는다. 바는 창 길이만큼 나눈다(5시간=5칸, 7일=7칸, 24시간=6시간씩 4칸, 30일=나누지 않음). 칸 수는 TokenCore가 정한다. 푸터의 범례는 눈금 옆 설명으로 옮기고, 헤더의 앱 로고와 중복된 설정 버튼을 뺀다. "남은 %"일 때 눈금 방향(HG-010)은 바꾸지 않는다.
- **수용 기준**: T(`LedgerBoardTests/testRulerDivisionsFollowTheWindow`), T(`LedgerSurfaceTests/testTheHeroIsNotACard`).
- **선행**: M3-02 · **위험**: 가장 빡빡한 한도라는 뜻이 사라지지 않게 문구와 VoiceOver 라벨에 남긴다.

### M3-12 Inspector를 카드 묶음에서 폼과 표로 · M
- **목표**: 설정 화면이 macOS 설정처럼 읽힌다. 같은 모양의 카드 12개를 없앤다.
- **파일**: `LedgerInspector.swift`, `LedgerInspectorPanels.swift`, `LedgerTokens.swift`, `LedgerText.swift`, `Tests/LedgerSurfaceTests.swift`
- **접근**: 구획은 테두리 상자 대신 제목과 헤어라인으로 나누고, 폼 폭을 제한해 라벨과 스위치를 가깝게 둔다. 공급자는 표 하나로 만들고 꺼진 공급자는 아래에 접힌 줄로 모은다. 제목과 똑같은 행 라벨(주 표시, 전역 단축키)을 정리한다. 사이드바의 왼쪽 색 막대와 앱 로고를 뺀다. 일별 막대는 폭을 제한한다.
- **수용 기준**: T(`LedgerSurfaceTests/testTheInspectorIsAFormNotCards`), T(`LedgerSurfaceTests/testProvidersAreOneTable`).
- **선행**: M3-10 · **위험**: 기존 동작(키 저장·폴더 선택·연결 확인)이 모두 남아야 한다.

### M3-13 스위치와 선택 컨트롤을 macOS 것으로 · S
- **목표**: 직접 그린 스위치·분할 버튼 대신 시스템 컨트롤을 쓴다.
- **파일**: `LedgerTokens.swift`, `LedgerInspector.swift`, `LedgerDebugRender.swift` 또는 `TokenMonitorApp.swift`, `Tests/LedgerSurfaceTests.swift`
- **접근**: 헤드리스 렌더에서만 그린 모양을 쓰고 앱에서는 `Toggle(.switch)`와 `Picker(.segmented)`를 쓴다. 헤드리스 PNG가 실제 모습과 달라지므로, 실제 창으로 Inspector를 그리는 디버그 화면 값을 추가한다.
- **수용 기준**: T(`LedgerSurfaceTests/testControlsAreNativeOutsideHeadlessRenders`). 픽스처로 실제 창 PNG 생성 exit 0.
- **선행**: M3-12 · **위험**: 스위치의 접근성 라벨은 M3-08에서 필수로 바꾼다.

### M3-14 앱 아이콘 다시 그리기 · S
- **목표**: 그라디언트 게이지와 네 갈래 반짝이를 없애고 제품의 핵심(칸으로 나뉜 눈금과 지금 위치)을 단순한 모양으로 그린다.
- **파일**: `Scripts/generate-app-icons.swift`, `Resources/Assets.xcassets/AppIcon.appiconset/`, `Resources/TokenPilot.icns`, `Sources/TokenApp/Resources/TokenPilotMark.png`
- **접근**: 코드로 그린다. 16px에서도 읽히도록 작은 크기는 칸 수를 줄인다. 따로 되돌릴 수 있게 이 작업만 커밋한다.
- **수용 기준**: 스크립트 exit 0, 아이콘 10개 크기 일치, 번들의 icns 존재, 16·32·128·512px를 눈으로 확인. 채택 여부는 HG-014.
- **선행**: M3-11 · **위험**: 이미 배포된 아이콘과 달라진다.

### M3-15 팝오버 높이를 내용에 맞추기 · S
- **목표**: 공급자가 한두 개일 때 팝오버 절반이 비어 있지 않게 한다.
- **파일**: `LedgerBoardView.swift`, `LedgerTokens.swift`, `TokenMonitorApp.swift`, `Tests/LedgerSurfaceTests.swift`
- **접근**: 스크롤 안 내용의 높이를 재서 팝오버 높이를 정한다. 최대는 지금의 600이고 넘치면 스크롤한다.
- **수용 기준**: T(`LedgerSurfaceTests/testThePopoverFitsItsContent`). 픽스처로 실제 `NSPopover`의 `contentSize`가 공급자 1개와 6개에서 다르고 600을 넘지 않는지 임시 실행으로 확인한다.
- **선행**: M3-11 · **위험**: 행을 펼칠 때 높이가 함께 변한다. 실기 느낌은 HG-001에서 본다.

### G3 — M3 완료 판정
G2 전부 통과에 더해, 언어 5종(ko·en·ja·zh-Hans·zh-Hant) 각각 `--render-ledger <dir> --language <코드>` exit 0에 파일 8개.

---

## M4 — 문서와 정리

### M4-01 README와 저장소 지침을 새 UI로 · S
- **목표**: 공개 문서가 없는 화면을 소개하지 않는다.
- **파일**: `README.md`(필요하면 ko·ja·zh-CN), `AGENTS.md`, `Sources/TokenApp/AGENTS.md`
- **접근**: README의 "Bento popover", "Bento Overview", "⌘K command palette" 소개를 Ledger 보드·Inspector로 바꾼다. 지침 두 곳의 화면 표와 코드 맵에 `Ledger/`를 넣는다. M2-02에서 문구가 바뀌므로 `docs/assets`의 Ledger 이미지도 합성 픽스처로 다시 렌더하고 `Scripts/generate-readme-assets.py`로 합친다(Pillow가 없으면 설치하지 않고 STATUS에 남긴다). README 4종의 "유일한 예외는 Grok OAuth 주간 기능" 문장도 `docs/PRIVACY.md`의 "Opt-in usage lookups" 목록과 맞춘다(M2-09에서 발견). M3에서 화면과 아이콘이 바뀌므로 `docs/assets/`의 이미지를 모두 새 렌더로 다시 만든다.
- **수용 기준**: `rg -n "Bento|⌘K" README*.md` 결과 없음(HG-011에서 복원을 택하면 ⌘K는 유지). `rg -c "Ledger" AGENTS.md Sources/TokenApp/AGENTS.md` 두 파일 모두 1 이상. T(`TokenMonitorTests`) 실패 0.
- **선행**: M3 · **위험**: README 문구를 고정한 테스트가 있으면 같은 강도로 옮긴다.

### M4-02 출시 안내·App Store 문서 초안 갱신 · M
- **목표**: 심사 안내와 스토어 설명이 새 메뉴 위치와 최소 버전을 가리킨다.
- **파일**: `APP_LAUNCH_GUIDE.md`, `docs/app-store-listing.md`, `docs/app-store-review-notes.md`
- **접근**: Settings → Source Health, Settings → Privacy 경로와 Overview 설명을 Inspector 기준으로 고친다. 리뷰 노트의 테스트 수와 macOS 26 요구 표기를 현재 값(macOS 15+)으로 바꾼다. 심사 메모의 "OAuth 토큰·자격증명 파일을 절대 읽지 않는다"와 네트워크 목록도 실제 옵트인 기능과 맞춘다(M2-09에서 발견).
- **수용 기준**: `rg -n "Source Health|768 passing|state the macOS 26 requirement" docs/app-store-*.md` 결과 없음. T(`testPublicReleaseDocsDoNotExposePersonalLocalPathsOrCredentialFilenames`).
- **선행**: M3-05 · **위험**: 최종 검수와 제출은 사람 몫이다(HG-009, HG-003). 샌드박스 폴더 선택은 HG-007 전까지 "확인됨"으로 쓰지 않는다.

### M4-03 안 쓰는 Ledger 문구와 디자인 문서 현행화 · S
- **목표**: 쓰이지 않는 문구 키를 없애고 디자인 문서의 구현 현황을 맞춘다.
- **파일**: `LedgerText.swift`, `docs/redesign-v2/03-design-ledger.md`, `Tests/LedgerBoardTests.swift`
- **접근**: 계획 시점에 안 쓰이는 키가 15개였다. 남은 키만 지우고, 표의 모든 키가 소스에서 쓰이는지 보는 테스트를 추가한다.
- **수용 기준**: T(`LedgerBoardTests/testEveryLedgerKeyIsUsed`).
- **선행**: M3-07 · **위험**: 실행 중에 조합하는 키는 스캔에 잡히지 않는다. 지우기 전에 확인한다.

### G4 — M4 완료 판정
G3 전부 통과에 더해 `gitleaks git --redact --no-banner` 0건. 이후 남는 것은 사람 게이트뿐이므로 루프는 멈춘다(`docs/LOOP.md` 6절 8항).

---

## 게이트 제안

HG-010~013은 M1-01에서 `docs/HUMAN_GATES.md`로 옮겼다. 정본은 그 표다.

### HG-001 실기 확인표 (지금 해도 된다)

`make bundle` 뒤 앱을 열어 확인하고, 실패한 번호만 STATUS에 적으면 M1-13부터 작업이 된다.

1. 팝오버가 열리고 보드 스크롤과 행 펼침이 된다.
2. 닫았다가 20초 넘게 지나 다시 열면 갱신된다(M1-10).
3. ⌘R이 갱신하고 ⌘,가 Inspector를 연다. Inspector가 앞에 있을 때 ⌘,가 빈 창을 열지 않는다(M1-09, M1-10).
4. Inspector 6개 패널의 토글·선택·입력이 저장되고, 닫았다 열어도 탭과 창 크기가 유지된다.
5. API 키 저장, 알림 테스트의 결과 메시지가 보인다(M1-08).
6. 키체인 승인 창을 무시해도 다른 공급자가 계속 갱신된다. 창은 키마다 실행당 한 번만 뜨고, 거부하면 카드의 연결 확인을 눌러야 다시 뜬다. 설정을 여는 것만으로는 뜨지 않는다(M1-03~05).
7. 일반 → 고급의 legacy 설정·History 창이 열리고 버튼이 동작한다(M2-07).
8. macOS 알림 권한을 새 화면에서 허용할 수 있다(M2-08).

## 후보 (작업 아님)

- HG-006 결정 대기: 번다운 균등선, 위젯, 노치, 다계정, 스크립트 provider, 자동 업데이트.
- 시간 초과한 공급자의 마지막 값을 "오래됨"으로 유지. 지금은 행의 값이 사라진다. M1-03~05 뒤 필요성을 다시 본다.
- SwiftPM native 빌드 시스템 이행. 현재 도구가 폐기 예정 경고를 내지만, 바꾸면 문자열 카탈로그를 읽는 방식도 바꿔야 한다.
- `TOKENPILOT_SIGN_IDENTITY=-`일 때 `build.sh`가 exit 1로 끝나는 문제(F11). 기본 경로에는 영향이 없다.
- legacy History(히트맵·예측·내보내기)를 Inspector로 이식.

## 계획 씨앗에서 고치거나 버린 것

- "실기 QA를 M1 첫 작업으로": 루프가 통과로 칠 수 없는 사람 확인이라 HG-001 확인표로 옮겼다.
- "`ScopedBookmarksAgent` 4건은 환경 실패": 재현되지 않았다. 실제 실패는 문서 경로 1건이다.
- "M5 배포 준비": 계정 조작과 제출은 HG-003·007·009로, 문서 초안만 M4-02로 남겼다.
- "M6 옛 Overview 삭제": 테스트 약화 금지와 충돌해 HG-012로 보냈다.
- "미사용 힌트·경과 눈금 구현 완료": 실제 데이터에서는 거의 나오지 않아 M1-07과 M2-05로 다시 잡았다.
