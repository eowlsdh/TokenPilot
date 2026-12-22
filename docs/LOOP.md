# TokenPilot Ledger v2 마감 루프 지침

`/loop`가 깨울 때마다 이 문서를 처음부터 따른다. 이전 반복이나 이전 모델의 기억보다
**디스크와 git의 상태**를 믿는다.

- 저장소: 이 문서가 있는 저장소 루트 (현재 작업 디렉터리)
- 작업 브랜치: `eowlsdh/ledger-v2` (2026-12-22 Ledger v2 셸 커밋에서 시작)
- 원격: `origin` = 공개 GitHub `eowlsdh/TokenPilot` (MIT). **루프는 push하지 않는다.**
- 모델 역할: 계획 = Fable (`docs/PLAN_PROMPT.md`), 구현 = Opus (이 문서). 모델이 바뀌어도
  문서와 git만으로 이어 간다.

## 실행 명령

```text
/loop docs/LOOP.md를 처음부터 읽고 그대로 따라 TokenPilot Ledger v2 마감을 한 반복 진행하세요. 상태는 docs/STATUS.md와 git에서 복원하고, 멈춤 조건이면 보고한 뒤 루프를 끝내세요.
```

## 1. 기준 문서

| 파일 | 역할 |
| --- | --- |
| `docs/redesign-v2/01-competitor-gap-analysis.md` | 경쟁 앱 비교, 적용·보류 결정, 갭 표 |
| `docs/redesign-v2/02-name-license-distribution-audit.md` | 이름·MIT 라이선스·App Store·번들 ID 검토 |
| `docs/redesign-v2/03-design-ledger.md` | Ledger 디자인 정본 (토큰·레이아웃·컴포넌트 규칙) |
| `docs/redesign-v2/04-freeze-investigation-and-fixes.md` | 멈춤 조사, HTTP 타임아웃·어댑터 데드라인 계약 |
| `docs/PLAN.md` | Fable 계획 패스가 확정한 순서 있는 백로그 (작업 ID·수용 기준) |
| `docs/STATUS.md` | 현재 마일스톤 체크리스트, 다음 작업 1개, 승인 필요·질문 |
| `docs/HUMAN_GATES.md` | 사람만 할 수 있는 일. 루프가 통과로 치지 않는다 |

`docs/PLAN.md`가 없거나 `docs/STATUS.md`의 현재 체크리스트가 비어 있으면 구현을 시작하지 말고
멈춰서 "Fable 계획 패스 필요"라고 보고한다.

## 2. 승인 범위

사용자가 이 루프를 시작했다는 것은 아래를 승인했다는 뜻이다.

- 저장소 안 파일 생성·수정, `swift build`, `swift test`, `make bundle`, 디버그 렌더 실행
- `eowlsdh/ledger-v2` 브랜치 위의 `wip(M{N}): <요약>` 로컬 커밋
- 저장소 안 `build/` 아래 산출물·합성 픽스처 생성과 삭제
- `docs/STATUS.md`·`docs/HUMAN_GATES.md`·`docs/PLAN.md` 갱신

아래는 승인되지 않았다. 필요해지면 실행하지 말고 `docs/STATUS.md`의 「승인 필요 / 질문」 또는
`docs/HUMAN_GATES.md`에 적은 뒤 멈춘다.

- push, PR 생성, 원격 추가·변경, 태그, 릴리스, notarization, Sparkle/업데이트 피드 게시
- App Store Connect·Apple Developer 계정 조작, 앱 레코드 생성, 스크린샷 업로드, 심사 제출
- 번들 ID 변경(`com.tokenpilot.macos` → `com.<owner>.tokenpilot`)처럼 사용자 데이터·키를
  초기화하거나 되돌리기 어려운 변경
- 저장소 밖 파일 수정·삭제, 사용자가 만든 변경 되돌리기 (`git checkout --`, `git reset`, `git clean`, mass delete 금지)
- `.gitignore`에 있는 파일을 `git add -f`로 올리기. 비밀번호·API 키·토큰·인증서·계정 이메일·
  실제 사용자 로그·스크린샷 속 개인정보를 커밋하기
- 새 외부 의존성(SPM 패키지 포함) 추가, brew·pip·npm 설치
- 결제, 외부 전송, 게시·예약
- 테스트 삭제·약화, 린트 억제 주석으로 통과시키기, 실패를 "환경 문제"로 임의 면제하기

## 2.1 프라이버시 불변식 (절대)

- TokenPilot의 경계는 그대로다: 브라우저 쿠키, OAuth 토큰, 자격증명 파일, 프롬프트·응답 본문,
  다른 앱 키체인 항목을 읽거나 저장하지 않는다. 서버·DB·계정·분석·텔레메트리 없음.
- 실제 사용자 데이터(세션 JSONL, 한도 이력, App Support 파일)를 픽스처·문서·스크린샷·커밋에 넣지 않는다.
  디버그 렌더는 `TOKENPILOT_UI_TESTING=1` 합성 픽스처만 쓴다.
- 로그·문서·커밋 메시지에 절대 홈 경로와 계정 식별자를 남기지 않는다.
- `gitleaks`가 탐지하면 커밋하지 않고 멈춘다.

## 3. 매 반복

1. **복원**: `docs/STATUS.md`, `git status --short`, `git log --oneline -5`, 현재 브랜치를 읽는다.
   STATUS와 git이 어긋나면 git 기준으로 STATUS를 고친다. 루프가 만들지 않은 변경은 보존하고 STATUS에 적는다.
2. **멈춤 조건**(§6) 확인. 해당하면 보고하고 끝낸다.
3. **작업 하나 고르기**: 현재 마일스톤 체크리스트의 맨 위 미완료 항목 **1개**. 파일 1~5개와
   그 테스트 크기로 쪼갠다. 체크리스트가 없으면 `docs/PLAN.md`의 해당 마일스톤을 옮겨 온다.
4. **구현**: 먼저 실패하는 테스트(또는 재현)를 쓰고 통과시킨다. 디자인 변경은
   `docs/redesign-v2/03-design-ledger.md`의 토큰·규칙을 따른다.
5. **검증**: 아래 명령을 실행하고 출력 요약을 남긴다.
   - `swift build --build-system native -Xswiftc -warnings-as-errors`
   - `swift test --build-system native` (기대: 990+ 테스트, 실패 0. 단 ScopedBookmarksAgent에
     연결할 수 없는 셸에서는 보안 스코프 북마크 관련 4건이 환경 실패로 날 수 있다. 그 경우
     실패 메시지에 `ScopedBookmarksAgent`가 있는지 원문으로 확인하고 개수·이름을 STATUS에 적는다)
   - UI/화면을 바꿨으면 `TokenMonitor --render-ledger <dir>`(DEBUG)로 렌더하고 결과 파일 목록을 적는다.
   - 이 셸이 sandbox라서 `swift build`가 `sandbox-exec: Operation not permitted`를 내면
     `--disable-sandbox`를 붙인다. 이는 검증을 생략하는 것이 아니다.
6. **실패 처리**: 원인을 고치고 다시 검증한다. 같은 실패가 3회 연속이거나 2회 연속 진척이 없으면 멈춘다.
   실패한 채 다음 작업으로 넘어가지 않는다.
7. **커밋**: 초록이면 `wip(M{N}): <요약>`. 스테이징 후 `git diff --staged`를 읽고
   `export PATH="/opt/homebrew/bin:$PATH"` 후 pre-commit 훅(gitleaks)을 통과시킨다.
   커밋 메시지·코드·문서에 비밀, 실제 계정, 절대 홈 경로를 넣지 않는다.
8. **기록**: `docs/STATUS.md`를 갱신한다(§5 형식). 보고는 짧게: 완료 1줄, 검증 결과, 다음 작업.

## 4. 이 프로젝트의 빌드·테스트 규칙

- macOS 15.0+ / Swift 6 toolchain. SwiftPM은 `--build-system native` (기존 규칙, `Makefile`·`build.sh`와 동일).
- 사용자 디스플레이·화면 녹화 권한 없이 디자인을 확인할 때는 `TokenPilot --render-ledger <dir> [--light]`
  (DEBUG). `ImageRenderer`가 `ScrollView`와 AppKit 컨트롤을 못 그리므로 헤드리스 모드에서는
  `ledgerHeadless` 환경값으로 스택·커스텀 컨트롤을 쓴다. 이 경로를 깨뜨리지 않는다.
- GUI 앱 실행(`open build/TokenPilot.app`)은 셸에서 가능하면 한다. LaunchServices가 거부하면
  실패로 기록하지 말고 `docs/HUMAN_GATES.md`에 남긴다. **실행하지 않은 확인을 통과로 쓰지 않는다.**
- 새 UI 문구는 `Sources/TokenCore/Ledger/LedgerText.swift`의 ko/en에 추가한다. 기존 카탈로그
  (`Localizable.xcstrings`)와 섞지 않는다. ja/zh 번역 작업은 별도 항목이다.
- 새 순수 로직은 `TokenCore`로 두고 단위 테스트를 붙인다(테스트 타깃은 TokenCore만 링크한다).
  `Sources/TokenApp`의 타입은 테스트에서 직접 import할 수 없다.
- 기존 소스 스캔 테스트(`Tests/TokenMonitorTests.swift` 등)가 이전 화면의 문자열을 검사한다.
  화면을 지우거나 바꿀 때는 테스트를 정당하게 갱신한다. 통과를 위해 기능을 되돌리지 않는다.
- 외부 네트워크는 기본 금지. 테스트는 주입된 스텁 HTTP 클라이언트·합성 픽스처만 쓴다.
- 알림/키체인/파일 접근은 기존 서비스(`KeychainService`, `TokenPilotHTTPSession`,
  `LocalSourceFileWatcher`)를 통해서만 만진다. 새 `URLSession.shared` 호출을 만들지 않는다
  (10초 요청 타임아웃은 `TokenPilotHTTPSession`을 쓴다).

## 5. docs/STATUS.md 형식

```markdown
# STATUS

- 갱신: 2026-12-22 10:00 KST
- 브랜치: redesign/ledger-v2 / 마일스톤: M1 ...
- 마지막 검증: strict build 통과, swift test N개 중 실패 M, gitleaks 0, 렌더 파일 K개

## 마일스톤 (docs/PLAN.md)
- [x] M1 ...
- [ ] M2 ...

## 현재 마일스톤 체크리스트 (M1)
- [x] 끝난 작업
- [ ] 다음 작업

## 다음 작업 (1개)
- ...

## 승인 필요 / 질문
- ...

## 이번 반복 로그 (최근 5개)
- 2026-12-22 10:00 M1: ...
```

## 6. 멈춤 조건

해당하면 다음 반복을 예약하지 않고 보고한다.

1. gitleaks가 비밀을 탐지했다.
2. 같은 게이트가 3회 연속 실패했거나 2회 연속 진척이 없다.
3. 남은 작업이 모두 사용자 결정·승인·사람 게이트에 걸려 있다.
4. `docs/PLAN.md`가 없거나 현재 마일스톤 체크리스트가 비어 있다(계획 패스 필요).
5. 루프가 만들지 않은 변경과 충돌한다.
6. 사용자 제약과 작업이 충돌한다(예: 서버·DB·쿠키 읽기·새 의존성 요구).
7. 저장소 볼륨 여유가 20GB 아래거나 볼륨에 접근할 수 없다.
8. 모든 마일스톤의 자동 게이트를 통과했다(코드 완료).

멈출 때는 **완료한 일 / 남은 일 / 사람이 할 일**로 나눠 보고한다. 실패로 멈췄으면 에러 원문을 붙인다.

## 7. 커밋·PR을 요청받으면

push, PR, 태그, 릴리스, App Store 제출은 하지 않는다. 필요한 내용(브랜치 이름, 커밋 목록,
제안 PR 제목/본문)을 `docs/STATUS.md`의 「승인 필요 / 질문」에 적고 멈춘다.
