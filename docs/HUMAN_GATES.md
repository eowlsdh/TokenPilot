# HUMAN_GATES

루프가 통과로 칠 수 없는, 사람만 할 수 있는 확인·결정 목록. 존재하지 않거나 미완이면
`docs/STATUS.md`의 「승인 필요 / 질문」에 남기고, 해당 작업은 [blocked]로 표시한다.

| ID | 항목 | 하는 사람 | 완료 조건 |
| --- | --- | --- | --- |
| HG-001 | 새 Ledger UI 실기 확인 | 사용자 (또는 GUI를 열 수 있는 터미널) | `make bundle` 후 앱 실행 → 팝오버 열림·보드 스크롤·행 확장·⌘R/⌘, · Inspector 6패널·토글 저장·legacy 설정/History 창이 모두 동작 |
| HG-002 | 번들 ID 결정 | 사용자 | `com.tokenpilot.macos` 유지 또는 `com.<owner>.tokenpilot`로 변경(App Store Connect 앱 레코드 생성 전에만) |
| HG-003 | App Store Connect 앱 레코드·스크린샷·심사 제출 | 사용자 | App Store Connect에 앱 생성, 새 UI 스크린샷 5장, App Privacy 답변, 빌드 업로드·제출 |
| HG-004 | 상표 검색 (KIPRIS·USPTO) | 사용자 | "TokenPilot" 관련 동종 상품(9/42류) 상표 검색 결과 기록. 공개 API 조회 불가로 자동화하지 않음 |
| HG-005 | main 병합·릴리스 | 사용자 | PR #4 병합, v1.1.0 태그와 GitHub Release, Homebrew tap의 cask 갱신(자동으로 되지 않는다). 로컬 `redesign/ledger-v2`는 푸시하지 않는다 |
| HG-006 | 기능 범위 결정 | 사용자 | 위젯·노치·다계정·스크립트 provider 확장 중 이번 사이클에 넣을 항목 선택(갭 분석 3절 보류 항목) |
| HG-007 | 샌드박스 빌드에서 폴더 선택 흐름 | 사용자 | App Store entitlements 빌드를 실행해 권한 부여 후 공급자 데이터가 들어오는지 확인 |
| HG-008 | (선택) Icon Composer 아이콘 | 사용자 | macOS 26 아이콘 레이어(.icon) 생성 |
| HG-009 | App Store 리뷰 노트·설명 최신화 검수 | 사용자 | `docs/app-store-listing.md`·`docs/app-store-review-notes.md`가 새 UI와 일치하는지 확인 |
| HG-010 | 경과 눈금의 의미 | 사용자 | "남은 %" 표시(기본값)에서는 채움이 남은 양, 눈금이 지난 시간이라 서로 비교되지 않는다. 눈금을 남은 시간 위치로 옮길지(추천) 지금 규칙을 유지할지 선택 |
| HG-011 | 새 셸에서 빠진 기능 | 사용자 | 팝오버 고정(⌘P), 명령 팔레트(⌘K), HUD 단축키(⌘⇧M), App Store 리뷰 요청 중 되살릴 항목 선택 |
| HG-012 | 옛 Overview 화면 삭제 | 사용자 | 도달 경로가 없는 화면이다. 삭제하면 이를 검사하는 소스 스캔 단언 10곳 이상을 옮기거나 없애야 한다. 삭제 또는 유지 선택 |
| HG-013 | 동의형 자격증명 프로브 | 사용자 | 기본 꺼짐인 동의형 조회(Claude·Codex 사용량, Grok 요금제·주간, OpenCode Go, Kiro)가 각 도구가 저장한 토큰이나 키를 읽는다. "자격증명 파일을 읽지 않는다"는 원칙의 예외로 유지할지, App Store 빌드에서만 뺄지, 모두 제거할지 선택. 유지하면 고급 설정의 Codex 한도 힌트 설명("TokenPilot never reads … Codex access tokens")도 고쳐야 한다. 바로 아래의 Codex 사용량 조회를 켜면 사실과 다르다 |
| HG-014 | 새 화면과 아이콘의 모양 | 사용자 | M3-10~14가 끝난 뒤 `make bundle`로 실행해 화면과 새 아이콘을 보고 채택 여부를 정한다. 아이콘은 M3-14 커밋 하나만 되돌리면 이전 것으로 돌아간다 |
| HG-015 | 일본어·중국어 문구 검수 | 원어민 | 앱의 새 화면 문구(`LedgerText.swift`의 ja·zh-Hans·zh-Hant)와 `docs/app-store-listing.md`의 같은 언어 설명이 기계 번역이다. 읽어 보고 고칠 문장을 표시 |
| HG-016 | LICENSE 저작권자 이름 | 사용자 | 공개 저장소에 어떤 이름을 적을지. 정하기 전까지 PR에는 main의 현재 표기(`TokenPilot`)를 그대로 둔다. 한 번 공개하면 이력에 남는다 |
