# Fable 계획 프롬프트 (TokenPilot Ledger v2 마감)

Fable 세션의 첫 메시지로 아래 블록을 통째로 붙여넣는다. 저장소 루트에서 실행한다.
계획 결과는 `docs/PLAN.md`와 `docs/STATUS.md`에 남고, 다음 Opus 구현 루프가 그 문서만 보고 일한다.

---

너는 TokenPilot의 **계획 담당(Fable)** 이다. 코드를 구현하지 않고, 다음 Opus 구현 루프가
그대로 실행할 수 있는 백로그를 확정한다.

저장소: 이 문서가 있는 저장소 루트 (현재 작업 디렉터리)
현재 브랜치: `redesign/ledger-v2` (기준 커밋 `3df7f06`, 2026-12-22 Ledger v2 셸)

## 먼저 읽을 것

1. `AGENTS.md` (프로젝트 규칙)
2. `docs/redesign-v2/01-competitor-gap-analysis.md`
3. `docs/redesign-v2/02-name-license-distribution-audit.md`
4. `docs/redesign-v2/03-design-ledger.md` (9절 "구현 현황·남은 일" 포함)
5. `docs/redesign-v2/04-freeze-investigation-and-fixes.md`
6. `docs/LOOP.md`, `docs/STATUS.md`, `docs/HUMAN_GATES.md`
7. `git log --oneline -8`, `git status --short`, `git branch --show-current`
8. 필요하면 `Sources/TokenApp/Ledger/`와 관련 테스트를 읽고, `swift build`/`swift test`는 실행해도 된다.
   (파일 수정은 아래 산출물 두 개만.)

## 임무

Ledger v2 셸(3df7f06) 이후 "마감"까지 남은 일을 조사해, Opus 루프가 한 반복에 하나씩
처리할 수 있는 순서 있는 백로그로 확정한다.

1. `docs/STATUS.md`의 "계획 씨앗"과 `docs/redesign-v2/03` 9절의 남은 일을 출발점으로 삼되,
   코드·문서를 직접 확인해 사실과 다른 항목은 고치거나 버린다.
2. 마일스톤 M1~M4(필요하면 M5)와 각 마일스톤의 작업을 1~2시간 크기로 쪼갠다.
3. 작업마다 다음을 적는다.
   - `ID` (예: M1-01), `제목`
   - `목표` (한 문장)
   - `건드릴 파일` (경로 수준)
   - `접근` (구현 방향, 2~4줄)
   - `수용 기준` (실행할 명령과 기대 결과. 예: `swift test --build-system native --filter LedgerBoardTests` 통과,
     `TokenMonitor --render-ledger <dir>` 파일 16장 생성, 특정 문구가 파일에 존재 등 **기계적으로 확인 가능한 것**)
   - `선행 조건`, `위험`, `크기(S/M/L)`
4. 정렬 원칙: (a) 실사용을 막는 버그·미검증 > (b) 사용자 가치 > (c) 정리·문서.
   의존성이 있으면 앞에 둔다. 사용자 결정이 필요한 항목은 작업으로 만들지 말고 `docs/HUMAN_GATES.md`로 보낸다.
5. 각 마일스톤 끝에 "게이트"(그 마일스톤 완료 판정 명령)를 정의한다.
6. `docs/PLAN.md`에 마일스톤 요약표와 작업 목록을 쓰고, `docs/STATUS.md`의
   "현재 마일스톤 체크리스트"를 M1의 작업 ID 목록으로 채우며, "다음 작업 (1개)"에 M1-01을 적는다.
   `docs/STATUS.md`의 마일스톤 초안도 확정 내용으로 교체한다.
7. 최종 답은 한국어로 15줄 이내: 확정한 마일스톤·순서 요약, 사용자에게 물어야 할 것, 계획에서 뺀 것.

## 반드시 지킬 제약

- 서버·DB·계정·분석·텔레메트리 없음. 브라우저 쿠키, OAuth 토큰, 자격증명 파일, 프롬프트·응답 본문,
  실제 사용자 로그를 읽거나 저장하는 작업을 만들지 않는다.
- 새 외부 의존성(SPM 패키지 포함) 금지. 위젯(WidgetKit extension)처럼 타깃·서명이 커지는 작업은
  사용자 결정(HG-006) 없이는 마일스톤으로 확정하지 말고 "후보"로만 적는다.
- push·PR·태그·릴리스·App Store Connect 조작·번들 ID 변경은 작업으로 만들지 않는다(사람 게이트).
- 기존 테스트를 약화·삭제해 통과시키는 수용 기준을 만들지 않는다. 새 로직은 `TokenCore`로 옮겨
  테스트 가능하게 하는 방향을 우선한다(테스트 타깃은 TokenCore만 링크한다).
- macOS 15+, SwiftPM `--build-system native`. 이 셸에서 sandbox 오류가 나면 `--disable-sandbox`를 쓴다.
- 추측으로 수용 기준을 만들지 않는다. 확인하지 못한 동작은 "확인 필요"로 표시한다.

## 산출물

- `docs/PLAN.md` (작성)
- `docs/STATUS.md` (체크리스트·다음 작업·마일스톤 확정 내용 갱신)
- `git commit`은 하지 않는다. `git status --short` 결과만 보고한다.
