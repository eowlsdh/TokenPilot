# "간헐적으로 멈춤" 조사와 수정 (2026-12-22)

## 사용자가 보고한 증상

"지금 앱은 간헐적으로 멈추고 해서 문제있는 듯하다."

## 1. 재현과 계측

`TokenMonitor diagnose`(CLI, `UsageStore().refresh` + `DataSourceConnectionService().checkAll` 경로)로
실제 파이프라인을 돌렸다. **디버그(ad-hoc 서명) 바이너리**에서는 90초, 240초 넘게 끝나지 않았다.
`TOKENPILOT_TIMING=1`으로 단계별 시각을 찍자:

```
adapter start codex / deepseek / opencode / kiro / claude / gemini
adapter done  gemini 0.01s · kiro 0.06s · opencode 0.07s · codex 0.83s · claude 5.96s
(done deepseek 없음)
```

`deepseek` 어댑터가 끝나지 않고 있었다. 그런데 **같은 머신에서 서명된 릴리스 바이너리**
(`build/TokenPilot.app`)로 같은 `diagnose`를 돌리면 **0.8초**에 끝난다.

### 첫 번째 가설은 절반이 틀렸다 (기록용)

- 디버그 바이너리는 빌드할 때마다 ad-hoc 서명이 바뀐다. 그러면 macOS가 그 바이너리에 대해
  키체인 항목(DeepSeek API 키) 접근 동의 창을 띄우려 하고, 창을 답할 수 없는 헤드리스 셸에서는
  `SecItemCopyMatching`이 그대로 멈춘다. 90~240초 멈춤의 상당 부분은 이 프롬프트였다.
- 즉 **"디버그 바이너리가 90초 멈췄다"는 사실만으로 사용자 앱의 멈춤을 증명할 수 없다.**

## 2. 그래도 남는 실제 결함 (코드로 확인)

`UsageStore.refresh`는 활성 어댑터 전부를 하나의 `withTaskGroup`에 넣고 전부 끝날 때까지 기다린다.
그런데 어댑터 9곳이 `URLSession.shared.data(for:)`를 쓴다(Claude/Codex/Grok 프로브, Codex web usage,
DeepSeek 잔액, MiniMax, ProviderStatus 등). `URLRequest(url:)`의 기본 타임아웃은 **60초**,
세션 리소스 타임아웃은 사실상 무제한이다.

- 네트워크가 느리거나 막히면(캡티브 포털, VPN 이슈, DNS 지연) 그 어댑터가 최대 60초 넘게 붙잡힌다.
- 그 60초 동안 `refreshInProgress`가 true라서, 타이머·파일 감시·수동 새로고침은 모두
  `refreshQueued = true`만 하고 반환한다 → 화면의 "Updated …"는 그대로, 값도 그대로 = **멈춤**.
- 같은 호출이 네트워크 상태에 따라 빨리/느리게 끝나니 "간헐적"으로 보인다.
- 실제로 무제한 대기를 확인한 곳: `URLSession.shared` 사용 9곳 전부.

추가 증폭 요인:

- `LocalSourceFileWatcher`가 소스 로그 변경마다 refresh를 부른다. 쿨다운 3초라서 에이전트가
  작업 중이면 3초마다 refresh 패스가 돌고, 메인 액터에서 집계·history 갱신·수십 개 @Published
  발행이 이어진다.
- 팝오버를 열어도 최신화하지 않아(`refreshAfterPopoverOpen`은 시계만 갱신) 마지막 값이 그대로 보였다.
- 이전 팝오버는 글래스·그라디언트·3탭 + 3,273줄 Settings 뷰를 한 창에 담고 있었다(이전 기록:
  화면 전환 150ms/회, Settings가 Overview의 5.7배).

## 3. 수정

1. **`TokenPilotHTTPSession` 추가** (`Sources/TokenCore/Services/TokenPilotHTTPSession.swift`)
   - 요청 10초 / 리소스 20초, `waitsForConnectivity = false`, 쿠키 저장 없음(ephemeral).
   - `bounded(_:)`로 `URLRequest` 기본 60초를 10초로 낮춘다.
   - `URLSession.shared`를 쓰던 9개 클라이언트를 모두 이 세션으로 교체.
2. **어댑터별 20초 데드라인** (`UsageStore.refresh`)
   - 어댑터 task와 타이머 task를 경쟁시켜, 20초가 지나면 어댑터에 취소를 요청하고 끝나기를
     기다리지 않은 채 `.timedOut`으로 기록한다. 처음에는 `withTaskGroup`이라 취소에 응답하지 않는
     호출(키체인 승인 대기)을 끝까지 기다렸다. 2026-12-22 M1-03에서 비구조화 task로 바꿨다.
   - 막힌 호출은 돌아올 때까지 스레드를 하나 차지한다. M1-04부터 그동안은 같은 provider를 다시
     시작하지 않고 바로 `refreshTimeout`으로 보고한다. 이 처리가 없으면 새로고침마다 하나씩 쌓여
     동시성 스레드 풀이 차고 앱 전체가 멈춘다(수정 전 코드로 돌린 테스트에서 실제로 멈췄다).
   - 해당 provider는 `refreshTimeout` capacity error로 보고되고, 나머지 provider는 정상 반환.
   - 테스트용으로 `adapterDeadlineSeconds`를 주입할 수 있게 했다(기본 20초).
   - 2026-12-22 M1-05에서 승인 창의 반복을 줄였다. 읽은 키와 거부를 앱 종료까지 기억하고, 저장 여부 표시는
     키를 읽지 않는 조회로 바꿨다. 키마다 실행당 첫 승인 창은 여전히 뜬다(이유는 `docs/PLAN.md` M1-05).
3. **파일 감시 refresh 하한 15초** — `WakeRefreshGate.shouldRefresh(..., minimumInterval: 15)`로
   에이전트 로그가 쏟아질 때의 refresh/재렌더 폭주를 막는다.
4. **팝오버 열 때 최신화** — 마지막 refresh가 20초보다 오래됐으면 팝오버가 열릴 때 백그라운드 refresh.
5. **가벼운 팝오버** — 새 Ledger 보드는 글래스·그라디언트·탭 없는 단일 컬럼이고, 설정·이력은
   별도 Inspector 창으로 나갔다. 매 refresh마다 다시 그려지는 트리가 훨씬 작다.

## 4. 검증

- `swift build --build-system native --disable-sandbox -Xswiftc -warnings-as-errors` 성공.
- 새 테스트 `Tests/RefreshDeadlineTests.swift`
  - 30초 걸리는 어댑터가 있어도 0.3초 데드라인으로 refresh가 5초 안에 반환하고,
    해당 provider는 `refreshTimeout` 오류, 정상 provider는 snapshot을 반환.
  - `bounded(URLRequest)`가 60초 기본값을 10초로 낮추고, 더 짧은 명시 타임아웃은 보존.
  - 바운드 세션 설정(요청 4초 → 리소스 8초, 쿠키 없음, 대기 없음).
- 전체 테스트: 990개 중 4개 실패. 4개 모두 `ScopedBookmarksAgent`에 연결할 수 없는 이 실행 환경
  때문에 기존부터 실패하던 보안 스코프 북마크 테스트다(`ProviderSourceAccessTests` 3건,
  `TokenPilotServicesTests`의 동일 테스트 1건). 이번 변경과 무관함을 실패 메시지
  (`message could not be sent to ScopedBookmarksAgent`)로 확인했다.
- 서명된 릴리스 바이너리의 `diagnose`는 수정 전에도 0.8초로 정상이었다(위 1절 참고).
- **남은 한계**: 이 셸은 GUI 앱을 실행할 수 없어(LSUIElement 앱을 LaunchServices로 열지 못함)
  사용자의 실제 "멈춤"을 서명된 앱에서 재현하지는 못했다. 위 수정은 코드에서 확인한 멈춤
  경로(무제한 네트워크 대기, refreshInProgress 고착, 감시자 폭주)를 직접 겨냥한다.
  다시 멈춘다면 `sample TokenMonitor 5 -file ~/Desktop/tp-sample.txt`의 스택을 받아 원인을 좁힌다.
