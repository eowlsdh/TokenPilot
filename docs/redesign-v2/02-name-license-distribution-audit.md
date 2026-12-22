# 앱 이름·라이선스·배포 검토 (2026-12-22)

## 결론

- **GitHub 공개(MIT): 지금 이름 그대로 가능.** 저장소 `eowlsdh/TokenPilot`은 이미 MIT로 공개돼 있고
  `gitleaks git` 332커밋 스캔에서 유출 0건이다.
- **Mac App Store: "TokenPilot"이라는 이름의 앱은 미국·한국 스토어 검색 결과에 없다.**
  다만 이름 등록 가능 여부는 App Store Connect에서 새 앱을 만들 때 그 순간에만 확정된다.
- **이름의 진짜 문제는 법이 아니라 검색성이다.** `TokenPilot`은 이미 여러 곳이 쓰고 있다(아래).
  같은 AI 코딩 도구 공간에도 같은 이름의 오픈소스가 있다. 유지하되, 설명·부제·번들 ID로
  "AI 코딩 쿼터 메뉴바 앱"임을 분명히 못 박는 것을 권한다.

## 확인한 것 (2026-12-22)

| 확인처 | 결과 |
|---|---|
| Mac App Store US/KR 검색 API (`TokenPilot`) | 정확히 같은 이름의 앱 **없음** (macSoftware·iOS 모두) |
| Mac App Store에서 `TokenBar` | **점유됨** — Levani Kirkitadze, `ge.tokenbar.app`. 이전 기본값 도메인 `com.<owner>.TokenBar`의 이름으로 되돌아가면 안 된다 |
| GitHub 검색 `tokenpilot` | 저장소 85개. 그중 LLM/토큰 공간에 동명 프로젝트 다수: `cesaremcasa/tokenpilot`(Claude Code·Codex 로컬 토큰 측정), `abd3-shl/tokenpilot`("TokenPilot AI" 프롬프트 최적화), `waycodehq/TokenPilot`(에이전트 라우팅), `tokenpliot/tokenpilot` |
| 내 저장소 | `eowlsdh/TokenPilot`, 2026-06-05 생성, MIT, 2026-12-01 마지막 push |
| npm | `tokenpilot` 없음. `token-pilot`은 있음(코드 탐색 MCP 서버, 다른 제품) |
| 웹 | `tokenpilot.com` = Token Pilot Games, `tokenpilot.io` = Solana 토큰 생성기, `tokenpilot.app` = Solana 토큰 런치 도구, `tokentpilot.com` = AI API 게이트웨이 |
| 상표 DB | **미확인.** USPTO 공개 검색 API가 이 환경에서 404를 냈다. KIPRIS·USPTO 공식 검색은 사람이 한 번 더 확인해야 한다 |

## 이름에 대한 판단

- 지금 당장 상표 침해로 보이는 같은 업종(소프트웨어 유틸리티, macOS)의 사용은 검색되지 않았다.
  하지만 "TokenPilot"은 암호화폐·AI 게이트웨이 쪽에서 이미 여러 회사가 쓰는 이름이라 검색
  결과가 섞인다. 2026년 12월 App Store에는 비슷한 앱이 60개 넘게 쏟아진 상태여서,
  이름만으로는 차별화가 더 어렵다.
- **권장: 이름은 유지한다.** GitHub 저장소·README·바이너리(`TokenPilot`), CLI(`tokenpilot`),
  기존 다운로드 경로를 다 바꾸는 비용이 이득보다 크다. 대신 App Store 부제와 첫 문장을
  "AI 코딩 쿼터, 메뉴바에서"처럼 기능으로 정의하고, README 상단에 비제휴 고지를 유지한다.
- 이름을 바꿀 거라면 **App Store 제출 전에만** 바꾸는 게 맞다. 제출 후에는 앱 이름을 바꿔도
  리뷰·URL·리뷰가 따라오지 않는다.

## 라이선스(MIT)에서 손볼 것

1. `LICENSE`의 저작자 표기가 `Copyright (c) 2026 TokenPilot`으로 되어 있다. MIT의 저작권자는
   제품명이 아니라 사람/법인 이름이어야 한다. `Copyright (c) 2026 <이름>`으로 바꾼다.
2. MIT는 **이름(상표) 사용 권한을 주지 않는다**는 한 줄을 README에 둔다:
   "TokenPilot 이름과 로고는 이 프로젝트의 이름이며 MIT 라이선스로 허락되지 않는다."
3. README의 비제휴 고지(Anthropic·OpenAI·Google·xAI 등)는 그대로 둔다. provider 로고는
   상표 폴백(파일 제거 시 SF Symbol) 구조를 유지한다.
4. 파일럿 이름을 쓴 제3자 앱·서비스와 혼동되지 않게 `NOTICE` 또는 README에
   "독립 오픈소스 유틸리티"라고 적는다.

## 번들 ID

- 현재: `com.tokenpilot.macos` / `com.tokenpilot.TokenCore`.
- 소유한 적 없는 도메인의 역순 표기다. 기술적으로는 앱 ID를 먼저 등록한 팀의 것이 되므로
  동작에는 문제가 없지만, 나중에 다른 곳이 이 네임스페이스를 쓰면 헷갈릴 수 있다.
- **아직 App Store에 제출하지 않았으므로 지금이 바꾸기 가장 쉬운 시점이다.**
  권장: `com.<owner>.tokenpilot`(+`com.<owner>.tokenpilot.core`).
  바꾸면 기존 `com.tokenpilot.macos` UserDefaults·키체인 서비스 이름이 초기화된다.
  현재 설치는 테스트 데이터뿐이니 이번 개편에서 같이 옮기는 것이 깔끔하다.
  (이번 커밋에서는 아직 바꾸지 않았다. App Store Connect 앱 레코드를 만들기 전에 결정한다.)

## Apple Developer / App Store 상태

- 이 Mac의 빌드는 이미 Apple 개발자 팀으로 서명돼 있다: `codesign`에 TeamIdentifier가 나온다(값은 적지 않는다).
  (앱 번들은 ad-hoc이 아니라 실제 서명이다.)
- App Store용 자산은 이미 있다: `Resources/TokenPilot-AppStore.entitlements`
  (app-sandbox, user-selected read-only, network client), `Resources/PrivacyInfo.xcprivacy`,
  `docs/app-store-listing.md`, `docs/app-store-review-notes.md`.
- **아직 제출 전이다.** 저장소의 사전 제출 체크리스트에서 사람이 해야 할 항목이 남아 있다:
  스크린샷 5장, 샌드박스 빌드에서 폴더 선택 권한 흐름 확인, App Store Connect 앱 레코드 생성,
  (선택) Icon Composer 아이콘.
- 샌드박스 빌드는 로컬 파일 접근이 "사용자가 고른 폴더"로 제한된다. 새 UI의 Providers 화면은
  이 흐름을 전제로 설계해야 한다.
- App Privacy 답변: 수집 없음. `PrivacyInfo.xcprivacy`는 UserDefaults(CA92.1)와 파일 타임스탬프
  (C617.1)의 required-reason API만 선언한다.

## 보안·개인정보 (GitHub 공개 전 확인)

- `gitleaks git --redact` 로 332 커밋 스캔 → 0건. CI(`.github/workflows/ci.yml`)가 push/PR마다
  같은 스캔과 `.gitignore` 검증을 먼저 돌린다.
- `pre-commit`에 gitleaks 훅, `.gitleaks.toml`에 이 저장소용 허용 규칙이 있다.
- 저장소 안의 앱 데이터(`state.json`)는 0600 권한의 로컬 상태 파일이다. 커밋 여부를 계속
  `.gitignore`로 막는다. 이번 개편 스크린샷·문서에는 실제 provider 비밀값·경로를 넣지 않는다.
- 새 UI 코드는 기존 경계를 그대로 따른다: 프롬프트/응답 본문·쿠키·OAuth 토큰·자격증명 파일을
  읽지 않는다. API 키는 키체인에만 저장하고 UI에는 "저장됨" 여부만 표시한다.
