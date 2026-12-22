# AI 토큰·쿼터 추적 앱 비교와 TokenPilot 갭 분석

기준일: 2026-12-22 (KST). 가격·기능은 각 제품의 공개 README·제품 페이지·App Store 검색 결과를 그날 읽은 값이다.
TokenPilot의 현재 동작은 이 저장소 `main`(4ca8943)의 코드와 실제 마치에서 확인한 값만 적었다.

## 1. 시장에 뭐가 있나

2026년 말 Mac 메뉴바 AI 사용량 추적기는 이미 빽빽하다. Mac App Store 미국 스토어에서
"Claude Code usage", "Codex usage", "AI quota monitor", "Claude usage"로 검색된 Mac 앱은
서로 다른 60여 개였고, 대부분 2026년 9~12월에 나왔으며 평가가 아직 0개다. 이 시장에서
"provider 수"로 이기는 것은 불가능하다. CodexBar가 이미 119개를 무료(MIT)로 덮는다.

| 제품 | 형태·가격 | 강점 | 약점 |
|---|---|---|---|
| **CodexBar** (steipete) | Mac 메뉴바 + 위젯 + CLI + Linux, MIT, 23.7k★ | 119개 provider, 세션/주간/월간 창과 리셋 카운트다운, Codex·Claude 번다운(균등 사용선), 로컬 비용 스캔, 상태 페이지 폴링, 위젯, 다국어 23개, 적응형 새로고침 | provider에 따라 브라우저 쿠키·OAuth·API 키·CLI 로그인이 필요. 쿠키 자동 가져오기는 Full Disk Access·Keychain 프롬프트를 부른다. 범위가 넓어 선택 UI가 크다 |
| **ccusage** | 터미널 CLI, MIT, 19.8k★ | Claude Code·Codex·opencode·Gemini CLI 등 20개 에이전트의 일/주/월/세션/5시간 블록 보고서, 상태줄. 로그 기반 비용 추정의 표준 | 플랜 잔여 한도가 아니라 로그 추정치. v20.1.0부터 일일 텔레메트리 핑 기본 켜짐(`DO_NOT_TRACK=1`로 해제) |
| **Claude Usage Tracker** (hamed-elfayome) | Mac 메뉴바 + 위젯, MIT, macOS 13+ | Claude 심층(세션·주간·모델별 주간·추가 사용·Enterprise 지출·Console), 모든 바에 **시간 경과 마커와 페이스**, "Limiting Quota"(가장 먼저 막는 한도), 다중 프로필·자동 전환, 위젯 6종, 알림 75/90/95%, 상태줄, 작업 시간/주말 페이스 제외 | Claude 중심 → Codex·Gemini·Grok·Antigravity·Muse 추가됨. 설정에 스폰서, 하루 한 번 버전 핑 |
| **ClaudeBar** (tddworks) | Mac 메뉴바 + 노치 + Touch Bar, Apache-2.0, macOS 15+ | 31개 provider, 소진 시점 예측, 알림·웹훅, 노치/Touch Bar, 세션 훅, 일일 사용량, 테마, `~/.claudebar/extensions/` 스크립트 확장, URL 스킴 | API 모드에서 Claude Code 로그인을 대신 갱신. 기능이 많아 설정이 복잡 |
| **AI Battery** | Mac 메뉴바, GPL-3.0, macOS 13+ | Claude·Codex 각각 계정 3개, 리셋 카운트다운, 소진 예측 | provider 2종. GPL |
| **Vitals** | Mac 앱 + 메뉴바 + CLI, $14.99 일회(정가 $49) | 9개 provider의 세션·주간·월간·모델 한도와 페이스, **실행 중인 에이전트 세션·권한 요청까지 노치에서 표시**, 시스템 모니터 통합 | 유료, 알림 없음(메뉴바가 빨강으로 변하는 정도), 위젯 없음 |
| **Usagebar v2** | Mac 메뉴바, $9/$29 일회 | Claude Code·Codex 실시간 쿼터 + 리셋 알림, Antigravity·Cursor·Gemini CLI·Copilot·Windsurf 로컬 활동 | 유료. 5개 추가 에이전트는 "활동" |
| **OpenUsage** | Mac 메뉴바, MIT, macOS 15+ | **다른 도구의 로그인을 읽지 않는다**는 명시. 12개 provider, 한도 전 경고, 리셋 전 미사용 경고, 다계정 합산 카드 | 직접 로그인 입력이 필요 |
| **SessionWatcher** | Mac+Windows, $8.99~$79 | 22개 도구, 페이스·토큰·비용, 알림 70/90%, 위젯, 다계정 | 유료·클로즈드 |
| **Tokens 4 Breakfast** | Mac, 무료+$14.99 | 12개 provider(Gemini 포함), 페이스 예측, 구독 합산, 예산·알림, **아웃바운드 호출 감사 로그** | Pro 유료 |
| **Token Monitor** | Electron, MIT, 멀티플랫폼 | 56개 도구 토큰 집계, 40개 provider 한도, 기기 간 동기화 | Electron, 동기화는 서버 전제 |
| **Midas** / **QuotaBar** | 오픈소스 Mac 메뉴바 | 51개 / 21개 provider, API 가치 환산, 쿼터·리셋·비용 | CodexBar와 같은 범위 경쟁 |
| **ccusage 계열** Claude Code Usage Monitor, ccstatusline | 터미널 | 5시간 창 실시간 대시보드, 예측, 상태줄 | Claude 전용이거나 로그 추정 |

한 줄 요약: **넓이(CodexBar·ClaudeBar)** 와 **깊이(Claude Usage Tracker)**, 그리고
**에이전트 관찰(Vitals·Usagebar)** 로 시장이 갈렸다. TokenPilot은 "12개 provider,
쿠키 없음, 로컬 우선, 근거 라벨(provider 보고/로컬 활동/추정)"이라는 좁은 자리를 갖고
있지만, **그 자리의 강점이 화면에 드러나지 않고**, 요즘 기준이 된 페이스·번다운·위젯·
미사용 경고 같은 기본기가 빠져 있다.

## 2. TokenPilot 현재 상태 (코드·화면 확인)

확인한 것:

- 12개 provider: Claude Code, Codex, Antigravity CLI(Gemini), DeepSeek, Grok/xAI,
  opencode, Kiro, JetBrains AI, MiniMax, Z.ai, OpenRouter, Command Code.
- 팝오버 한 화면에 Overview / History / Settings 3탭. Overview는 "Accent Edge Hero" 카드
  + provider 벤토 + 접힌 Activity. Settings는 3,273줄 단일 뷰(설정 전환 실측 150ms/회).
- capacity 평가(`CapacityAssessment`: freshness·risk·forecast), 페이스 서비스
  (`CapacityPaceService`: safe/steady/hot, 소진 예상 시각), 한도 이력(`LimitHistoryStore`),
  알림(macOS·Telegram·Discord, 임계값), 상태 폴링, CLI(`summary/statusline/blocks/...`),
  공유 카드, JSON/CSV 내보내기, history, 5개 언어.
- 위젯 없음. 다계정 없음. 브라우저 쿠키·OAuth 토큰 재사용 없음(기본).

실제로 재현한 문제:

- `UsageStore.refresh`가 모든 활성 어댑터를 `withTaskGroup`으로 기다린다. DeepSeek 어댑터가
  키가 있으면 `URLSession.shared.data(for:)`를 타는데 **URLRequest 타임아웃을 정하지 않는다**
  (기본 60초, 리소스 타임아웃은 사실상 무제한). 실측에서 `TokenMonitor diagnose`가 90초를
  넘기거나 240초 넘게 끝나지 않았다. 어댑터 하나가 멈추면 refresh 전체가 멈추고
  `refreshInProgress`가 계속 true라서 이후 refresh는 큐에만 쌓인다 → 화면의 "멈춤".
- 팝오버를 열어도 데이터를 다시 읽지 않는다(`refreshAfterPopoverOpen`은 시계와 리뷰 프롬프트만
  갱신). 스크린샷의 "Updated 5 min ago"가 그 결과다.
- 같은 계열의 무제한 대기: `URLSession.shared`를 쓰는 Claude/Codex/Grok 프로브,
  Codex web usage, MiniMax, ProviderStatus 클라이언트에도 request 타임아웃이 없다.

## 3. 갭과 이번 개편에서의 처리

| # | 갭 (경쟁 기준) | TokenPilot 현재 | Leader | 이번 처리 |
|---|---|---|---|---|
| 1 | provider 수 (119) | 12개, 검증된 어댑터 | CodexBar | **하지 않음.** 수보다 "쿠키 안 읽고 검증된 12개"라는 경계를 유지. README에 그대로 명시 |
| 2 | 가장 먼저 막는 한도(Limiting Quota) | 없음. 카드가 provider 순서 | Claude Usage Tracker | **적용.** 팝오버 최상단 Hero = 지금 가장 빡빡한 창(위험도·남은 비율·리셋 임박 순) |
| 3 | 바 위 시간 경과 마커 + 페이스 문장 | 페이스 서비스는 있으나 "Safe pace" 칩 수준 | Claude Usage Tracker | **적용.** 바에 경과 시간 눈금, 문장은 "리셋까지 여유 / 리셋 전 소진 예상 (추정)" |
| 4 | 소진되면 언제인지(ETA) | 일부 카드에 "Est. empty" | ClaudeBar·AI Battery | **적용.** 예상 소진 시각 + 남은 시간(est.) 표기 |
| 5 | 번다운 차트(균등 사용선) | 한도 이력은 쌓지만 차트는 메뉴바 스파크라인뿐 | CodexBar | **부분 적용.** provider 상세에 한도 이력 스파크라인. 균등선 차트는 후속 |
| 6 | 리셋 전 미사용 경고 | 없음 | OpenUsage·CodexBar | **적용(문구).** 리셋 12시간 이내 & 남은 비율 60% 이상이면 "쓸 수 있는 여유" 한 줄 |
| 7 | 위젯 | 없음 | Claude Usage Tracker·CodexBar | **보류.** WidgetKit extension은 별도 타깃·서명 작업 |
| 8 | 노치/Dynamic Island/Touch Bar | 없음 | ClaudeBar·Vitals | **보류.** 노치 없는 모델 포함, 별도 창 |
| 9 | 다중 계정/프로필 | 없음 | Claude Usage Tracker·AI Battery·ClaudeBar | **보류.** 계정 자격증명 복제 없이 로그인 경로를 갈아엎어야 함(프라이버시 경계와 충돌) |
| 10 | 알림(임계값·리셋) | 있음(macOS·Telegram·Discord) | 다수 | **유지.** 새 Inspector의 Alerts 패널로 옮김 |
| 11 | 상태 페이지 폴링 | 있음 | CodexBar | 유지 |
| 12 | 로컬 비용·토큰 요약 | 있음(History) | ccusage·CodexBar | **적용.** 팝오버 하단 오늘 지표 스트립 + Inspector "사용량" |
| 13 | 다국어(23개) | 5개 | CodexBar | 유지(5개). 새 UI 문자열은 ko·en 우선 |
| 14 | 스크립트 확장 provider | 없음 | ClaudeBar | 보류 |
| 15 | 자동 업데이트 | 없음 | Claude Usage Tracker | 보류(Homebrew cask·Releases) |
| 16 | 설정 화면 응집/속도 | 3,273줄 단일 Settings, 탭 전환 150ms | — | **적용.** 팝오버에서 설정 제거 → 별도 Inspector 창(사용량/공급자/알림/메뉴바/일반/개인정보) |
| 17 | 팝오버 열 때 최신 값 | 안 함 | 다수 | **적용.** 열 때 20초 이상 지났으면 백그라운드 refresh |
| 18 | 멈춤 | refresh가 영원히 안 끝날 수 있음 | — | **수정.** 요청 타임아웃 + 어댑터별 데드라인 + refresh 완료 보장 |
| 19 | "근거 라벨"(provider 보고/로컬/추정/stale) | 있음(이 앱의 무기) | OpenUsage 정도 | **유지·전면 노출.** 행마다 출처 배지, 상세에 근거·신선도·다음 행동 |
| 20 | 디자인 | 글래스·그라디언트·벤토·탭 3개가 커밋마다 갈아엎어짐 | — | **적용.** 위키 디자인 토큰 기반 "Ledger" — 무채색 다크, 1px 경계, 6/8px 라운드, 숫자 tabular, 장식 제거 |

## 4. 적용하지 않은 것과 이유

- **쿠키·OAuth 토큰 재사용**: CodexBar·ClaudeBar는 브라우저 쿠키와 Keychain 항목을 읽는다.
  TokenPilot의 경계(쿠키 없음, 자격증명 파일 기본 미열람)를 깨므로 하지 않는다.
- **provider 수 경쟁**: 119개 vs 12개 싸움은 이미 끝났다. 대신 어댑터 하나마다 "무엇을 실제로
  아는지"를 라벨로 정확히 말한다.
- **원격 동기화/서버**: 사용자가 서버·DB 없이 간다는 조건. Token Monitor식 기기 동기화 제외.
- **텔레메트리**: ccusage v20.1.0의 기본 핑 같은 것은 넣지 않는다.

## 5. 출처 (2026-12-22 확인)

- CodexBar README: https://github.com/steipete/CodexBar
- Claude Usage Tracker README: https://github.com/hamed-elfayome/Claude-Usage-Tracker
- ClaudeBar README: https://github.com/tddworks/ClaudeBar
- ccusage guide: https://ccusage.com/guide
- ccusage vs Claude Code Usage Monitor: https://codetycoon.dev/blog/ccusage-vs-claude-code-usage-monitor
- 9 best AI usage trackers for Mac (Vitals 자체 비교): https://vitalsmac.com/best-ai-usage-tracker-for-mac
- Usagebar v2: https://usagebar.com/blog/usagebar-v2-multi-agent-usage-tracker
- AI Battery/CodexBar/Claude Usage Tracker 비교: https://aibattery.dev/guides/usage-trackers-compared
- Tokens 4 Breakfast 비교표: https://www.tokens4breakfast.app/best-ai-usage-tracker-mac
- Midas: https://midas-ai.dev/ · QuotaBar: https://github.com/QuotaBar/QuotaBar
- Mac App Store 검색 API(iTunes Search, US storefront, macSoftware), 2026-12-22
