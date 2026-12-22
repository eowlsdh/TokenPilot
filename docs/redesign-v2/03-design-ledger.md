# Ledger — TokenPilot v2 디자인 브리프

LLM Wiki `design/Design Master`, `design/tokens`, `design/decisions`, `design/components`
(2026-12-14 기준)를 TokenPilot에 맞게 옮긴 문서다. 위키가 요구하는 순서대로 쓴다.

## 1. Purpose

**"지금 나를 막는 한도가 무엇이고, 얼마나 남았고, 언제 리셋되고, 이대로 가면 언제 바닥나는가"**를
메뉴바를 열고 3초 안에 답한다. 상세·이력·설정은 팝오버에서 빼고 별도 Inspector 창으로 보낸다.

성공 기준: 첫 응시에서 (1) 가장 빡빡한 한도 하나, (2) 그 값과 리셋 시각, (3) 페이스 판정이
읽히고, 두 번째 응시에서 provider별 상태가 읽힌다. 사용자가 "이 숫자가 공식인지 추정인지"
물을 필요가 없어야 한다.

## 2. Tone

**조용한 계측기(quiet instrument).** 대시보드 마케팅 화면이 아니라 계기판이다.

- 회색은 모두 무채색이다(2026-12-22 변경: 남색 바탕에 하늘색 강조는 흔한 생성 화면처럼 보였다). 다크 배경 `#1C1C1E`,
  보조 면 `#242426`, 경계 `#39393C`, 본문 `#F0F0F1`, 보조 텍스트 `#ABABAF`. 라이트 배경 `#FFFFFF`, 보조 면 `#F4F4F5`,
  본문 `#19191A`. 값의 정본은 `LedgerPalette`이고 테스트가 무채색과 대비 4.5:1을 확인한다.
- 선택 표시(스위치, 사이드바)는 사용자가 macOS에서 고른 강조색을 따른다. 앱 고유의 파란색은 없다.
- **장식용 그라디언트, 과한 blur, 의미 없는 그림자 금지** (위키 `design/tokens`).
  유리 효과는 쓰지 않는다. 1px 헤어라인과 여백으로 위계를 만든다.
- 색은 "위험한 곳"에만 쓴다. 초록·노랑·빨강이 화면을 채우면 아무것도 눈에 띄지 않는다.
  숫자의 기본 색은 본문색이고, 30% 미만·리셋 임박 같은 경우에만 상태색을 입힌다.
- 한국어 문장은 비례폭(SF Pro/시스템), 숫자는 같은 글꼴의 `monospacedDigit()` (`design/decisions`:
  한글에 고정폭 금지, 숫자만 고정폭·정렬). SF Mono는 쓰지 않는다.
- 큰 숫자는 숫자만 크게, 단위는 작고 muted하게. (`42` 크게 `% 남음` 작게)

## 3. User Path

1. **메뉴바**: 기존 컴팩트 타이틀(예: `42% · 76%`)을 그대로 읽는다.
2. **팝오버 (보드)**: 헤더 → **Binding Hero** → provider 표 → 오늘 지표와 링크가 있는 푸터.
3. **행 클릭**: 그 자리에서 펼쳐져 모든 창·페이스·근거·오늘 사용량을 본다(별도 탭 없음).
4. **하단 `이력`/`설정`**: Inspector 창(리사이즈 가능)이 열린다. 사이드바:
   사용량 · 공급자 · 알림 · 메뉴바 · 일반 · 개인정보.
5. 데이터가 없으면: 빈 상태 카드 하나와 "공급자 설정 열기" 버튼. 샘플/목 데이터를 실제 값처럼
   보여주지 않는다.

## 4. Layout Archetype

- **Status Strip + Evidence Ledger** (위키 `design/components`의 권장 archetype). 카드 그리드가 아니다.
- 팝오버는 폭 420, 높이는 내용만큼(최대 600, 넘으면 표만 스크롤), 세로 단일 흐름. 카드 안에 카드를 넣지 않는다. 구획은 헤어라인으로 나눈다.
- Hero는 오직 하나. "지금 가장 빡빡한 한도"만 크게 보여준다. 나머지는 조용한 목록.
- Inspector는 사이드바 184px + 본문 스크롤. 본문은 폼/표/막대 차트이며 카드를 쓰지 않는다. 구획은 제목과 헤어라인으로
  나누고, 라벨과 컨트롤이 멀어지지 않게 본문 폭을 600으로 제한한다. 제목이 그 아래 한 줄을 되풀이하면 제목을 뺀다.

```
┌────────────────────────────────────────────┐
│ TokenPilot              5분 전 업데이트됨 ↻ │  헤더 40
├────────────────────────────────────────────┤
│ 36%  Codex 5h 남음          가장 빡빡한 한도 │  Hero (카드 없음)
│      1시간 뒤 리셋 · 실험적 연결             │
│ ████ ███░ ░░░░ ░░│░ ░░░░                   │  눈금: 5시간=5칸, 7일=7칸
│ 리셋까지 유지 (추정)           시간 72% 지남 │
├────────────────────────────────────────────┤
│ ◆ Codex               5h  36%    7d  67%   │  표 (행 46)
│   5h · 1시간 뒤 리셋   ▓▓░░│░    ▓▓▓▓│░    │
│ ──────────────────────────────────────────│
│ ◆ DeepSeek                  Balance $3.34  │
│ ...                                        │
├────────────────────────────────────────────┤
│ 오늘 3.9K 토큰 $1.42 캐시 10%    이력… 설정 │  푸터 38 (스크롤 밖)
└────────────────────────────────────────────┘
```

## 5. Component Rules

- **라운드**: 버튼·입력칸·사이드바 선택 6px, 칩 4px. 구획을 둥근 상자로 감싸지 않는다.
- **숫자**: `tabular-nums`/`monospacedDigit()`. 우측 정렬. 단위는 숫자보다 2단계 작게.
- **바**: 표에서는 3px. 히어로는 10px 눈금을 창의 시간 단위로 나눈다(`LedgerWindow.rulerDivisions`). 채움은 정상일 때 본문색 계열, 위험할 때만 상태색. **시간 경과 눈금**을 1px 수직선으로
  바 위에 얹는다(창의 몇 %가 지났는지). 눈금은 색이 아니라 위치로 말한다.
- **출처·신선도**: `provider reported` / `local activity` / `stale` / `est.` 는 칩이 아니라 보조 줄의 글자로 쓴다.
  테두리 칩은 `MOCK`처럼 놓치면 안 되는 표시에만 쓴다. 색만으로 상태를 말하지 않는다(텍스트 병기).
- **행**: 아이콘 18px, 이름 13 semibold, 보조 11 muted. 44~48px. 클릭하면 펼침(아코디언)이며
  펼친 내용은 같은 행의 배경이 아니라 아래 헤어라인 안에 든다.
- **버튼**: 텍스트 버튼 또는 1px 테두리. 채워진 강조 버튼은 화면당 최대 하나.
- **포커스/접근성**: 모든 행은 Button이고 accessibilityLabel에 "provider, window, % 남음, 리셋"을
  문장으로 담는다. 증가 대비는 시스템 설정을 따른다.

## 6. Anti-Sameness Check

- 히어로 카드 ✗ → 테두리도 바탕도 없는 한 줄 구성. 숫자 위에 작은 라벨을 얹지 않는다.
- "모두 파란색" ✗ → 정상은 무채색. 색이 보이면 그곳이 문제다.
- 구획마다 둥근 테두리 상자 ✗ → 헤어라인과 여백.
- 값 옆의 상태 칩 나열 ✗ → 문장 속 글자.
- 벤토 그리드 ✗ → 단일 컬럼 목록.
- 글래스모피즘·블러 ✗ → 불투명 표면.
- 큰 원형 게이지·도넛 ✗ → 가는 가로 바.
- 이모지·아이콘 남발 ✗ → provider 공식 마크와 최소 SF Symbol만.
- 화면마다 다른 톤 ✗ → 팝오버와 Inspector가 같은 토큰 파일(`LedgerTokens.swift`)을 쓴다.

## 7. 새 UI가 쓰는 데이터

- `TokenPilotViewModel.capacityAssessments`(+ `capacityPresentations`) : 창별 남은 비율·리셋·위험도·신선도
- `TokenPilotViewModel.snapshots` : 오늘 토큰·비용·모델·상태 메시지
- `CapacityPaceService` : 창별 페이스(과속/안정)와 예상 소진 시각 (모두 `est.` 라벨)
- `TokenPilotViewModel.overviewUsage` : 오늘 지표 스트립
- `limitHistorySamples` : 펼친 상세의 한도 이력 스파크라인
- 출처 표기: `CapacityAssessment.eligibilityReason` / `observation.authority` / `freshness`
  → "provider 보고 / 로컬 활동 / 추정 / stale" 짧은 배지.

## 8. 구현 위치

- `Sources/TokenApp/Ledger/LedgerTokens.swift` — 색·타이포·간격·공통 뷰
- `Sources/TokenCore/Ledger/LedgerText.swift` — 새 UI 문구(ko/en)
- `Sources/TokenCore/Ledger/LedgerBoard.swift` — 화면 모델(바인딩 창 선택, 페이스 계산)
- `Sources/TokenApp/Ledger/LedgerBoardView.swift` — 팝오버 루트
- `Sources/TokenApp/Ledger/LedgerInspector.swift` — Inspector 창(사용량/공급자/알림/메뉴바/일반/개인정보)
- `Sources/TokenApp/Ledger/LedgerDebugRender.swift` — DEBUG 픽스처로 PNG 렌더
- 기존 `TokenPilotRootView`(3탭)는 팝오버에서 더 이상 쓰지 않는다. 이력·설정 등의 오래된 탭
  화면은 코드에 남아 있지만 새 동선에서는 열리지 않는다.

## 9. 구현 현황 (2026-12-22)

구현 완료:

- 팝오버 `LedgerRootView`(보드) + `LedgerInspectorView`(6개 패널) + 공통 토큰/컨트롤
  (`LedgerTokens.swift`, `LedgerText.swift`, `LedgerBoard.swift`, `LedgerBoardView.swift`,
  `LedgerInspector.swift`, `LedgerInspectorPanels.swift`).
- 바인딩 히어로, 시간 경과 눈금, 페이스 문장/짧은 칩, 미사용 힌트, 오늘 지표, provider 행 확장
  (모든 창·출처 배지·오늘 사용량·한도 이력 스파크라인), 미사용/실험/브리지 출처 라벨.
- 메뉴바·상태 아이템 로직, CLI, 알림 엔진, 히스토리 저장소는 기존 TokenCore/ViewModel을 그대로 사용.
- 이전 화면은 코드에 남아 있다. `History`와 `Settings`는 Inspector → 일반 → "고급"에서 기존 화면으로
  열 수 있고, `Overview`(Bento)는 새 보드로 완전히 대체되어 도달 경로가 없다.
- DEBUG 빌드에서 `TokenMonitor --render-ledger <dir> [--light] [--scenario <이름>] [--language <코드>] [--expanded]` 로 보드·Inspector 6개 패널을
  헤드리스 PNG로 렌더한다(`LedgerDebugRender.swift`). `ImageRenderer`는 `ScrollView`와 AppKit
  컨트롤을 그리지 못해서, `ledgerHeadless` 환경값이 켜지면 스크롤 컨테이너를 일반 스택으로,
  스위치·드롭다운·텍스트필드를 SwiftUI 도형 컨트롤로 바꿔 그린다.
- README 4개 언어의 화면 설명과 `docs/assets/readme-screenshot.png`를 새 렌더로 교체.

아직 하지 않은 것(갭 분석 3절의 보류 항목과 동일):

- 새 UI 문구의 ja / zh-Hans / zh-Hant 번역(현재 en 폴백, 기존 카탈로그 문자열은 각 언어 유지).
- 번다운 "균등 사용선" 차트, 위젯, 노치, 다계정, 스크립트 provider 확장, 자동 업데이트.
- 이전 Overview(Bento) 코드 삭제와 소스 스캔 테스트 정리(지금은 쓰이지 않는 코드로 남아 있음).
