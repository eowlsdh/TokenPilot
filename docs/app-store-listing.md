# App Store listing copy

Draft text for App Store Connect across all five shipped languages (`en-US`, `ko`, `ja`, `zh-Hans`, `zh-Hant`).
Every claim here is checked against what the app actually does — if the app changes, this changes with it.
Pair with `docs/app-store-review-notes.md`, which holds the reviewer notes and the App Privacy answers.

---

## English (`en-US`)

- **Name (30 char max):** `TokenPilot` (10)
- **Subtitle (30 char max):** `AI coding usage, menu bar` (25)
- **Promotional text (170 char max):**
  > See how much of your AI coding assistant quota is left without opening a dashboard. Reads what the tools already write on your Mac. No account, no telemetry. (157)
- **Keywords (100 char max, comma separated, no spaces):**
  ```
  gemini,claude,codex,quota,menubar,tokens,ai,usage,limit,monitor,cost,statusline
  ```
  (78 chars)
- **Description:**
  > **Know how much you have left before you run out.**
  >
  > TokenPilot puts your AI coding assistants' remaining usage in the macOS menu bar. It reads the
  > usage metadata those tools already write on your own Mac — nothing is uploaded, and there is no
  > account to create.
  >
  > **One glance, several assistants**
  > Claude Code, Codex, opencode, Kiro, Command Code, Antigravity / Gemini, Grok, JetBrains AI
  > Assistant, DeepSeek, MiniMax, Z.ai, and OpenRouter. Show them as one combined menu bar item or
  > as separate items, at the width you choose, and summon the popover from anywhere with a global
  > shortcut.
  >
  > **It tells you what it actually knows**
  > Some assistants publish a real remaining percentage. Others publish nothing, and all TokenPilot
  > can see is local activity. It never turns the second kind into the first: activity is labelled
  > as activity, estimates as estimates, stale readings as stale. If a number is a guess, it says
  > so — the point of a limit monitor is that you can trust it.
  >
  > **Warnings before the wall, not after**
  > Set thresholds per provider and window. Alerts can go to macOS notifications, and optionally to
  > Telegram or Discord if you set those up yourself.
  >
  > **History that answers questions**
  > Daily and weekly trends, an activity heatmap, cost and cache efficiency, and a breakdown by
  > model and by project. Export to JSON or CSV, or copy a redacted summary image card — with
  > prompts, file paths, and credentials excluded.
  >
  > **In your terminal too**
  > One TokenPilot line for your CLI status line — model, remaining quota, today's tokens and cost.
  >
  > **Private by construction**
  > No account. No analytics. No telemetry. Prompts, responses, API keys, OAuth tokens, and cookies
  > are never read — credential files are excluded by name before any file is opened. Network access
  > only happens for provider APIs you enable with your own key, and for alerts you configure.
  >
  > Available in English, Korean, Japanese, Simplified Chinese, and Traditional Chinese.
  >
  > TokenPilot is an independent utility and is not affiliated with, endorsed by, or sponsored by
  > Anthropic, OpenAI, Google, xAI, DeepSeek, Amazon, JetBrains, MiniMax, Z.ai, or OpenRouter.
- **What's New (first release):**
  > First release for macOS 15+ (with Liquid Glass on macOS 26+). Menu bar readouts for twelve AI
  > coding assistants, customizable global shortcut, threshold alerts, usage history with cost and
  > cache breakdowns, shareable summary cards, JSON/CSV export, and a CLI status line — all local-first,
  > with no account and no telemetry.

---

## 한국어 (`ko`)

- **이름 (30자 이내):** `TokenPilot` (10)
- **부제 (30자 이내):** `메뉴 막대 AI 코딩 사용량 모니터` (18)
- **프로모션 텍스트 (170자 이내):**
  > 웹 대시보드를 열지 않아도 Claude Code, Codex, Gemini 등 AI 코딩 도구의 남은 한도와 오늘의 토큰·비용을 메뉴 막대에서 바로 확인하세요. 계정·텔레메트리 없이 맥 안에서만 동작합니다. (108)
- **키워드 (100자 이내, 쉼표 구분, 공백 없음):**
  ```
  AI,클로드,코덱스,제미나이,토큰,사용량,할당량,메뉴바,개발자,비용,코딩,모니터
  ```
  (40 chars)
- **설명:**
  > **한도가 끊기기 전에 먼저 확인하세요.**
  >
  > TokenPilot은 Mac에 설치된 AI 코딩 도구의 남은 한도와 로컬 사용량을 macOS 메뉴 막대에 깔끔하게 띄워 줍니다. 도구가 이미 로컬에 남기는 사용량 메타데이터만 읽으며, 계정 생성이나 서버 업로드가 전혀 없습니다.
  >
  > **한눈에 보는 12개 AI 코딩 도구**
  > Claude Code, Codex, opencode, Kiro, Command Code, Antigravity / Gemini, Grok, JetBrains AI Assistant, DeepSeek, MiniMax, Z.ai, OpenRouter를 지원합니다. 메뉴 막대에 통합 표시하거나 제공자별 개별 항목으로 띄울 수 있고, 전역 단축키로 어디서든 팝오버를 열 수 있습니다.
  >
  > **아는 것과 추정치를 정직하게 구분합니다**
  > 실제 잔여 비율을 제공하는 도구는 공식 한도를 표시하고, 로컬 활동만 남기는 도구는 로컬 활동으로만 표시합니다. 로컬 활동을 공식 할당량처럼 꾸미지 않고, 추정치·실험적 소스·오래된 데이터를 분명히 라벨링합니다.
  >
  > **벽에 부딪히기 전에 미리 받는 알림**
  > 제공자·한도 창별 임계값 알림과 일일/주간/월간 토큰 예산 가드레일을 설정할 수 있습니다. macOS 기본 알림은 물론, 원할 경우 직접 설정한 Telegram 또는 Discord로도 알림을 받을 수 있습니다.
  >
  > **작업 패턴을 읽는 히스토리**
  > 최근 7일·월간 추이, GitHub 스타일 활동 히트맵, 캐시 적중률 및 요청당 비용 효율, 모델·프로젝트별 분포를 확인하세요. JSON·CSV 내보내기 또는 민감 정보가 제거된 PNG 요약 카드 복사 기능을 제공합니다.
  >
  > **터미널 상태 표시줄 연동**
  > CLI status line용 한 줄 요약을 출력해 터미널 작업 중에도 현재 모델과 잔여 한도, 오늘의 토큰·비용을 확인할 수 있습니다.
  >
  > **설계부터 프라이버시 우선**
  > 계정 없음. 분석 SDK 없음. 텔레메트리 없음. 프롬프트 본문, 응답, API 키, OAuth 토큰, 브라우저 쿠키는 절대 읽지 않으며, 사용자가 직접 켠 공식 키 기반 API 및 알림 전송 외에는 외부 네트워크 통신을 하지 않습니다.
  >
  > 지원 언어: 한국어, 영어, 일본어, 중국어(간체), 중국어(번체).
  >
  > TokenPilot은 독립 유틸리티이며 Anthropic, OpenAI, Google, xAI, DeepSeek, Amazon, JetBrains, MiniMax, Z.ai, OpenRouter와 제휴하거나 후원받는 앱이 아닙니다.
- **새로운 기능 (첫 출시):**
  > macOS 15+ 공식 지원(macOS 26+ Liquid Glass 대응) 첫 출시입니다. 12개 AI 코딩 어시스턴트 메뉴 막대 모니터링, 사용자 지정 전역 단축키, 임계값·예산 알림, 비용·캐시 효율 히스토리, 공유 카드 이미지 복사, JSON/CSV 내보내기, CLI 상태 표시줄 기능을 제공합니다.

---

## 日本語 (`ja`)

- **名前 (30文字以内):** `TokenPilot` (10)
- **サブタイトル (30文字以内):** `メニューバーで AI 使用量を監視` (16)
- **プロモーションテキスト (170文字以内):**
  > ダッシュボードを開かずに Claude Code・Codex・Gemini など AI コーディングツールの残り枠とローカル使用量をメニューバーで確認。アカウント登録もテレメトリも不要です。 (95)
- **キーワード (100文字以内, カンマ区切り・空白なし):**
  ```
  AI,Claude,Codex,Gemini,トークン,使用量,クォータ,メニューバー,開発者,コスト,監視,CLI
  ```
  (56 chars)
- **概要:**
  > **上限に達する前に、残り枠をひと目で把握。**
  >
  > TokenPilot は、AI コーディングアシスタントの残り利用枠とローカル使用量を macOS のメニューバーに表示するローカルファーストのユーティリティです。ツールが Mac 上に保存している使用量メタデータのみを読み取り、アカウント作成やデータ送信は一切行いません。
  >
  > **12 の主要 AI コーディングツールに対応**
  > Claude Code、Codex、opencode、Kiro、Command Code、Antigravity / Gemini、Grok、JetBrains AI Assistant、DeepSeek、MiniMax、Z.ai、OpenRouter に対応。統合表示またはツール別の個別表示を選べ、グローバルショートカットでどこからでもポップオーバーを開けます。
  >
  > **確かな情報と推定を明確に区別**
  > 公式の残り割合を出力するツールはその値を表示し、ローカルの活動ログのみが取得できるツールはローカル活動として正直にラベル付けします。推定値・実験的ソース・古いデータは明示されるため、数値を安心して信頼できます。
  >
  > **しきい値アラート＆予算ガードレール**
  > ツールや制限ウィンドウごとの通知しきい値に加え、日・週・月のローカル予算を設定できます。macOS 通知のほか、ご自身で設定した Telegram や Discord へも通知可能です。
  >
  > **開発の振り返りに役立つ履歴分析**
  > 7日間・月間トレンド、活動ヒートマップ、キャッシュヒット率やリクエスト単価、モデル別・プロジェクト別の内訳を表示。JSON/CSV 出力や、パス・プロンプト・認証情報を含まない PNG 共有カードのコピーにも対応しています。
  >
  > **CLI ステータスライン対応**
  > ターミナルのステータスラインにモデル名・残り枠・今日のトークン数とコストを 1 行で表示できます。
  >
  > 対応言語：日本語、英語、韓国語、中国語（簡体字・繁体字）。
  >
  > TokenPilot は独立したユーティリティであり、Anthropic、OpenAI、Google、xAI、DeepSeek、Amazon、JetBrains、MiniMax、Z.ai、OpenRouter と提携・推奨・スポンサー関係にありません。
- **新機能 (初回リリース):**
  > macOS 15 以降対応（macOS 26 以降では Liquid Glass に対応）の初回リリース。12 種の AI コーディングアシスタント監視、カスタムグローバルショートカット、しきい値アラート、コスト・キャッシュ分析履歴、共有カードコピー、JSON/CSV エクスポート、CLI ステータスラインを搭載。

---

## 简体中文 (`zh-Hans`)

- **名称 (30字以内):** `TokenPilot` (10)
- **副标题 (30字以内):** `菜单栏 AI 编程用量与限额监控` (15)
- **宣传文本 (170字以内):**
  > 无需打开网页控制台，直接在 macOS 菜单栏查看 Claude Code、Codex、Gemini 等 AI 编程助手的剩余限额与本地用量。无需账号，无遥测上传。 (77)
- **关键词 (100字以内, 英文逗号分隔, 无空格):**
  ```
  AI,Claude,Codex,Gemini,Token,配额,用量,菜单栏,开发者,费用,监控,编程助手
  ```
  (47 chars)
- **描述:**
  > **在触发限流前，提前看清剩余额度。**
  >
  > TokenPilot 将你使用的 AI 编程助手剩余额度与本地使用情况直观呈现在 macOS 菜单栏中。它只读取工具已写入你 Mac 本地的用量元数据，无需注册账号，也不会上传任何数据。
  >
  > **一站查看 12 款 AI 编程助手**
  > 支持 Claude Code、Codex、opencode、Kiro、Command Code、Antigravity / Gemini、Grok、JetBrains AI Assistant、DeepSeek、MiniMax、Z.ai 与 OpenRouter。支持合并展示或分项独立展示，并可通过全局快捷键随时呼出窗口。
  >
  > **区分真实限额与本地估算，诚实透明**
  > 凡是工具提供真实剩余百分比的，按官方数据展示；仅提供本地记录的，明确标注为“本地活动”，绝不伪装成官方配额。估算值、实验性来源与陈旧数据均有清晰标识。
  >
  > **提前预警，远离突然停机**
  > 按提供方与限额窗口自定义提醒阈值，同时支持按日/周/月设置本地令牌预算。支持 macOS 系统通知，以及你自行配置的 Telegram / Discord 提醒。
  >
  > **清晰的历史趋势与效率分析**
  > 提供 7 天与月度趋势图、活动热力图、缓存命中率、单次请求成本以及模型与项目分布。支持导出 JSON / CSV，或一键复制已脱敏的 PNG 用量分享卡片。
  >
  > **本地优先，隐私为先**
  > 无账号、无统计分析、无遥测。绝不读取提示词、回复、API 密钥、OAuth 令牌或浏览器 Cookie。仅在你主动配置对应密钥或通知渠道时才发起相关网络请求。
  >
  > 支持英语、韩语、日语、简体中文与繁体中文。
- **新功能 (首发版本):**
  > 首个正式版本，支持 macOS 15 及以上系统（macOS 26+ 原生 Liquid Glass 质感）。包含 12 款 AI 编程助手监控、自定义全局快捷键、阈值预警、缓存与成本分析历史、分享卡片复制、JSON/CSV 导出以及终端状态栏支持。

---

## 繁體中文 (`zh-Hant`)

- **名稱 (30字以內):** `TokenPilot` (10)
- **副標題 (30字以內):** `選單列 AI 程式設計用量監控` (15)
- **宣傳文字 (170字以內):**
  > 無需開啟網頁控制台，直接在 macOS 選單列查看 Claude Code、Codex、Gemini 等 AI 程式設計助手的剩餘額度與本機用量。免帳號、無遙測上傳。 (75)
- **關鍵字 (100字以內, 英文逗號分隔, 無空格):**
  ```
  AI,Claude,Codex,Gemini,Token,配額,用量,選單列,開發者,費用,監控,程式助手
  ```
  (47 chars)
- **描述:**
  > **在觸及限流之前，先看清剩餘額度。**
  >
  > TokenPilot 將 AI 程式設計助手的剩餘額度與本機使用狀況直接放進 macOS 選單列。它只讀取工具已寫入你 Mac 本機的用量中繼資料，無需建立帳號，也不會上傳任何資料。
  >
  > **一眼掌握 12 款 AI 程式設計助手**
  > 支援 Claude Code、Codex、opencode、Kiro、Command Code、Antigravity / Gemini、Grok、JetBrains AI Assistant、DeepSeek、MiniMax、Z.ai 與 OpenRouter。支援整合顯示或依提供方獨立顯示，並可用全域快捷鍵隨時開啟。
  >
  > **誠實區分官方額度與本機活動**
  > 有官方剩餘比例就顯示官方讀數；僅有本機記錄時明確標示為「本機活動」，絕不將活動估算偽裝為官方配額。估算值、實驗性來源與過期讀數均清楚標註。
  >
  > **提前警示，不錯過重置時機**
  > 可依提供方與限額視窗設定提醒閾值，並支援每日/每週/每月本機權杖預算護欄。支援 macOS 通知，以及自行設定的 Telegram 或 Discord 推播。
  >
  > **完整的歷史趨勢與快取效率**
  > 提供 7 日與月度趨勢圖、活動熱力圖、快取命中率、單次請求成本及模型與專案分佈。支援匯出 JSON / CSV，或一鍵複製已去識別化的 PNG 分享卡片。
  >
  > 支援英語、韓語、日語、簡體中文與繁體中文。
- **新功能 (首發版本):**
  > 支援 macOS 15 以上系統（macOS 26+ 原生 Liquid Glass 效果）之首發版本。涵蓋 12 款 AI 程式設計助手監控、自訂全域快捷鍵、閾值提醒、快取與成本分析歷史、PNG 分享卡片複製、JSON/CSV 匯出與終端狀態列功能。

---

## Availability

**Minimum OS: macOS 15.0** (with native Liquid Glass on macOS 26+). App Store Connect reads this from the bundle, and the description states the exact floor so buyers on macOS 14 or earlier are not surprised.

---

## Screenshots — 5-slide Mac App Store Storyboard (2560×1600)

Shoot from the **sandboxed** App Store build (`TOKENPILOT_ENTITLEMENTS="$PWD/Resources/TokenPilot-AppStore.entitlements" ./build.sh` or `xcodebuild -scheme TokenPilot-AppStore`):

1. **Slide 1 — Menu Bar Close-Up & Live Popover (`"Remaining quota at a glance in your menu bar"`)**
   - Close-up crop of the macOS menu bar showing multi-provider blocks (`CL 82%`, `CX 64%`, `GM 91%`) with the Overview popover open underneath showing hero capacity + live reset countdown (`Reset in 51m`).
2. **Slide 2 — Honesty & Provenance (`"Knows real quotas from local estimates"`)**
   - Overview card pairing at least one official provider-reported percentage badge alongside one local-activity / estimated card so users immediately understand why TokenPilot never hallucinates remaining quota.
3. **Slide 3 — History, Trends & Share Card (`"Track burn rate, cache hit ratio & share clean summaries"`)**
   - History tab displaying the 7-day trend / 12-week heatmap hover tooltip and the redacted dark-cockpit PNG Share Card preview floating beside `"Copy Share Card"`.
4. **Slide 4 — Alerts & Privacy-First Sources (`"Before-the-wall notifications without uploading prompts"`)**
   - Settings → Source Health + Thresholds (`80%` / `Reset`) showing Folder-Grant access and explicit opt-in switches.
5. **Slide 5 — Terminal Status Line & Custom Shortcut (`"Also lives right inside your CLI prompt"`)**
   - Split showcase: Setup Guide's statusline copy bar + General's custom global shortcut selector (`⌘⇧Space` / `⌘⇧T` / `⌥⇧T` / `⌃⌥T`) next to a clean terminal prompt line.

Crop out desktop clutter, unrelated menu bar items, usernames, and raw local paths.
If no real data is available, Settings → Privacy → "Preview sample data when no source is connected" fills the UI with values clearly labelled `MOCK`; keep `MOCK` visible when capturing sample data.

---

## Claims deliberately not made

- No "official quota" language for providers where TokenPilot infers from local activity.
- Grok's local reading is remaining **context window**, not subscription quota, so it is not described as a limit.
- No "track your spending" claim beyond what the assistants themselves record.
- No affiliation, endorsement, or partnership implied with any provider.
