# STATUS

- 갱신: 2026-12-22 09:50 KST
- 브랜치: `redesign/ledger-v2` / 마일스톤: (계획 대기)
- 마지막 검증: strict build(debug·release) 통과, `swift test` 990개 중 4개 실패(이 셸에서
  `ScopedBookmarksAgent` 연결 불가로 인한 보안 스코프 북마크 4건, 기존 환경 실패), gitleaks
  332커밋+작업트리 0건, Ledger 헤드리스 렌더 16장(다크·라이트 각 8)
- 계획 상태: **Fable 계획 패스 대기.** `docs/PLAN.md` 없음. `docs/PLAN_PROMPT.md`를 먼저 실행한다.

## 완료된 기준선 (`3df7f06`, 2026-12-22)

- Ledger v2 셸: 팝오버 보드(`Sources/TokenApp/Ledger/Ledger*`), Inspector 창 6패널,
  바인딩 히어로·경과 눈금·페이스 문장/칩·미사용 힌트·오늘 스트립·행 확장·한도 이력 스파크라인.
- 멈춤 대응: `TokenPilotHTTPSession`(요청 10초·리소스 20초)로 `URLSession.shared` 9곳 교체,
  어댑터 20초 데드라인(`refreshTimeout`), 파일 감시 15초 하한, 팝오버 열 때 20초 지났으면 갱신.
- 테스트 `Tests/RefreshDeadlineTests.swift` 3건. 디버그 렌더 `TokenMonitor --render-ledger <dir> [--light]`.
- 문서 `docs/redesign-v2/01~04`. README 4개 언어·README 합성 이미지 갱신.
- 알려진 미완: 실기 GUI 미확인(HG-001), 새 문구 ja/zh 미번역, Ledger 순수 로직 단위 테스트 없음,
  이전 Overview 코드 미삭제, 번들 ID 미결정(HG-002).

## 마일스톤 (초안 · Fable 계획 패스가 확정)

- [ ] M1 실기 QA와 즉시 버그 수정: `make bundle` 실행 확인, 새 팝오버·Inspector·legacy 창 동작, 발견 버그 수정
- [ ] M2 로직을 테스트 가능한 곳으로: Ledger 파생 로직(바인딩 선택·정렬·페이스·라벨)을 `TokenCore`로 옮기고 단위 테스트, 문서 정합성
- [ ] M3 번역·접근성: 새 Ledger 문구 ja/zh-Hans/zh-Hant, VoiceOver 라벨 점검
- [ ] M4 기능 후속(사용자 선택, HG-006): 번다운 균등선·위젯·노치·다계정 중 선택분
- [ ] M5 배포 준비: App Store 스크린샷·설명·리뷰 노트 갱신, 샌드박스 폴더 흐름 확인(HG-003·007·009)
- [ ] M6 정리: 쓰이지 않는 이전 Overview(Bento) 화면·관련 소스 스캔 테스트 정리

## 현재 마일스톤 체크리스트

- [ ] Fable 계획 패스 실행(`docs/PLAN_PROMPT.md`) → `docs/PLAN.md` 작성, 이 체크리스트를 M1로 채움

## 다음 작업 (1개)

- Fable 계획 패스: `docs/PLAN_PROMPT.md`를 붙여넣어 `docs/PLAN.md`와 M1 체크리스트를 확정한다.
  그다음 Opus 루프(`docs/LOOP.md` 실행 명령)를 시작한다.

## 계획 씨앗 (Fable이 검토 후 채택/폐기)

- 실기 QA 체크리스트를 M1의 첫 작업으로: 팝오버 열림·스크롤·행 확장, ⌘R/⌘,, 열 때 refresh,
  Inspector 6패널의 토글·픽커·텍스트필드 저장/재오픈 유지, legacy Settings/History 창.
- `LedgerBoard.build`/`isMoreBinding`/`LedgerWindow` 파생 로직을 `TokenCore`의 순수 타입으로
  옮기고 단위 테스트(바인딩 창 선택 tier, elapsedFraction, paceSentence, source 라벨).
- 새 Ledger 문구(ko/en 약 110키)의 ja·zh-Hans·zh-Hant 번역.
- 미사용 이전 Overview 화면과 그 소스 스캔 테스트 정리(또는 유지 결정).
- `docs/app-store-listing.md`·`docs/app-store-review-notes.md`·`docs/PRIVACY.md`를 새 UI 기준으로 갱신.
- (보류) 번다운 균등선 차트, 위젯, 노치, 다계정, provider 확장 스크립트, 자동 업데이트.

## 승인 필요 / 질문

- 번들 ID: `com.tokenpilot.macos` 유지 vs `com.<owner>.tokenpilot` 변경(HG-002, 미출시라 지금이 가장 쉬움).
- App Store Connect 앱 레코드·스크린샷·제출(HG-003), 상표 검색(HG-004), push/PR(HG-005).
- 위젯·노치·다계정 등 이번 사이클 포함 범위(HG-006).

## 이번 반복 로그 (최근 5개)

- 2026-12-22 09:45 Ledger v2 셸 + 타임아웃 수정 커밋 `3df7f06`. strict build(debug·release) 통과,
  `swift test` 990개(실패 4: ScopedBookmarksAgent 환경), gitleaks 0, 렌더 16장.
