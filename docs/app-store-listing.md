# App Store listing copy

Draft text for App Store Connect across all five shipped languages (`en-US`, `ko`, `ja`, `zh-Hans`, `zh-Hant`).
Every claim here is checked against what the app actually does — if the app changes, this changes with it.
The text describes the App Store (sandboxed) build, which has no lookup that relies on another tool's sign-in.
Keywords follow App Store Connect's rules, checked on 2026-12-25: 100 bytes (one Korean, Japanese, or Chinese
character is three), more than two characters each, and no names of other apps or companies.
Pair with `docs/app-store-review-notes.md`, which holds the reviewer notes and the App Privacy answers.

---

## English (`en-US`)

- **Name (30 char max):** `TokenPilot` (10)
- **Subtitle (30 char max):** `AI coding usage, menu bar` (25)
- **Promotional text (170 char max):**
  > See how much of your AI coding assistant quota is left without opening a dashboard. Reads what the tools already write on your Mac. No account, no telemetry. (157)
- **Keywords (100 bytes max, comma separated, no spaces):**
  ```
  quota,limits,tokens,monitor,tracker,developer,assistant,statusline,terminal,budget,cost,heatmap,cli
  ```
  (99 bytes)
- **Description:**
  > **Know how much you have left before you run out.**
  >
  > TokenPilot puts your AI coding assistants' remaining usage in the macOS menu bar. It reads the
  > usage metadata those tools already write on your own Mac — it is not uploaded, and there is no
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
  > Set thresholds per provider and window, and token budgets by day, week, or month. Alerts can go to
  > macOS notifications, and optionally to Telegram or Discord if you set those up yourself.
  >
  > **History that answers questions**
  > Seven-day and monthly trends, an activity heatmap, cache hit rate and cost per request, and a
  > breakdown by model and by project. Export to JSON or CSV, or copy a redacted summary image card — with
  > prompts, file paths, and credentials excluded.
  >
  > **In your terminal too**
  > One TokenPilot line for your CLI status line — model, remaining quota, today's tokens and cost.
  >
  > **Private by construction**
  > No account. No analytics. No telemetry. Prompts and responses are never extracted or stored. Browser
  > cookies, and the sign-in tokens and credential files of other tools, are never read. By default
  > TokenPilot itself sends no request. Network access happens only for provider APIs you enable with your
  > own key, status pages when you check your connections, and alerts you set up. On macOS 27.3 or later,
  > if your App Store account is in the United States, the app asks Apple for your age range, as California
  > law requires. macOS handles that and the account country check, and may contact Apple to do so.
  > TokenPilot saves and sends neither.
  >
  > Available in English, Korean, Japanese, Simplified Chinese, and Traditional Chinese.
  >
  > TokenPilot is an independent utility and is not affiliated with, endorsed by, or sponsored by
  > Anthropic, OpenAI, Google, xAI, DeepSeek, Amazon, JetBrains, MiniMax, Z.ai, or OpenRouter.
- **What's New (first release):**
  > First release, for macOS 15 and later. Menu bar readouts for twelve AI
  > coding assistants, customizable global shortcut, threshold alerts, usage history with cost and
  > cache breakdowns, shareable summary cards, JSON/CSV export, and a CLI status line — all local-first,
  > with no account and no telemetry.

---

## 한국어 (`ko`)

- **이름 (30자 이내):** `TokenPilot` (10)
- **부제 (30자 이내):** `메뉴바 AI 코딩 사용량 모니터` (17)
- **프로모션 텍스트 (170자 이내):**
  > 웹 대시보드를 열지 않아도 Claude Code, Codex, Gemini 등 AI 코딩 도구의 남은 한도와 오늘의 토큰·비용을 메뉴바에서 바로 확인하세요. 도구가 맥에 남긴 사용량 기록을 읽습니다. 계정도 텔레메트리도 없습니다. (128)
- **키워드 (100바이트 이내, 쉼표 구분, 공백 없음):**
  ```
  할당량,토큰사용량,개발자,터미널,인공지능,코딩도구,상태표시줄,대시보드
  ```
  (100 bytes)
- **설명:**
  > **한도가 끊기기 전에 먼저 확인하세요.**
  >
  > TokenPilot은 Mac에 설치된 AI 코딩 도구의 남은 한도와 로컬 사용량을 macOS 메뉴바에 보여 줍니다. 도구가 이미 로컬에 남기는 사용량 메타데이터를 읽으며, 계정을 만들 필요가 없고 사용량을 서버에 올리지 않습니다.
  >
  > **한눈에 보는 12개 AI 코딩 도구**
  > Claude Code, Codex, opencode, Kiro, Command Code, Antigravity / Gemini, Grok, JetBrains AI Assistant, DeepSeek, MiniMax, Z.ai, OpenRouter를 지원합니다. 메뉴바에 하나로 묶거나 공급자별로 나누어 띄우고 너비도 고를 수 있으며, 전역 단축키로 어디서든 팝오버를 열 수 있습니다.
  >
  > **아는 것과 추정한 것을 구분합니다**
  > 남은 비율을 알려 주는 도구는 그 값을 보여 주고, 로컬 활동만 남기는 도구는 로컬 활동으로만 표시합니다. 로컬 활동을 한도처럼 꾸미지 않으며, 추정치와 오래된 값에는 그렇다고 적습니다.
  >
  > **한도에 닿기 전에 받는 알림**
  > 공급자와 한도 기간마다 알림 기준을 정하고, 일일·주간·월간 토큰 예산도 둘 수 있습니다. 알림은 macOS 알림으로 받고, 직접 설정하면 Telegram이나 Discord로도 받습니다.
  >
  > **궁금한 것에 답하는 기록**
  > 최근 7일·월간 추이, 활동 히트맵, 캐시 적중률과 요청당 비용, 모델·프로젝트별 분포를 볼 수 있습니다. JSON·CSV로 내보내거나 요약 카드를 이미지로 복사할 수 있고, 어느 쪽에도 프롬프트·파일 경로·자격 증명은 들어가지 않습니다.
  >
  > **터미널 상태 표시줄 연동**
  > CLI status line용 한 줄 요약을 출력해 터미널 작업 중에도 현재 모델과 잔여 한도, 오늘의 토큰·비용을 확인할 수 있습니다.
  >
  > **설계부터 프라이버시 우선**
  > 계정 없음. 분석 없음. 텔레메트리 없음. 프롬프트와 응답은 꺼내거나 저장하지 않습니다. 브라우저 쿠키, 다른 도구의 로그인 토큰과 자격 증명 파일은 읽지 않습니다. 기본값에서 TokenPilot이 직접 보내는 요청은 없습니다. 직접 저장한 키로 쓰는 공급자 API, 연결 확인 때의 상태 페이지, 직접 설정한 알림에만 네트워크를 씁니다. macOS 27.3 이상에서 App Store 계정 국가가 미국이면 캘리포니아 법에 따라 Apple에 연령대를 요청합니다. 계정 국가와 연령대 확인은 macOS가 처리하며, 이때 Apple과 통신할 수 있습니다. TokenPilot은 둘 다 저장하거나 보내지 않습니다.
  >
  > 지원 언어: 한국어, 영어, 일본어, 중국어(간체), 중국어(번체).
  >
  > TokenPilot은 독립 유틸리티이며 Anthropic, OpenAI, Google, xAI, DeepSeek, Amazon, JetBrains, MiniMax, Z.ai, OpenRouter와 제휴하거나 후원받는 앱이 아닙니다.
- **새로운 기능 (첫 출시):**
  > macOS 15 이상을 지원하는 첫 출시입니다. 12개 AI 코딩 어시스턴트 메뉴바 모니터링, 사용자 지정 전역 단축키, 임계값·예산 알림, 비용·캐시 효율 히스토리, 공유 카드 이미지 복사, JSON/CSV 내보내기, CLI 상태 표시줄 기능을 제공합니다.

---

## 日本語 (`ja`)

- **名前 (30文字以内):** `TokenPilot` (10)
- **サブタイトル (30文字以内):** `AI コーディングの使用量をメニューバーに` (21)
- **プロモーションテキスト (170文字以内):**
  > ダッシュボードを開かなくても、Claude Code、Codex、Gemini などの AI コーディングツールの残り枠をメニューバーで確認できます。ツールが Mac に記録している使用量データを読み取ります。アカウント登録は不要で、テレメトリもありません。 (129)
- **キーワード (100バイト以内, カンマ区切り・空白なし):**
  ```
  トークン,クォータ,使用量,開発者,ターミナル,生成AI,プログラミング
  ```
  (92 bytes)
- **概要:**
  > **上限に達する前に、残り枠をひと目で把握。**
  >
  > TokenPilot は、AI コーディングツールの残り枠とローカルの使用量を macOS のメニューバーに表示するローカルファーストのユーティリティです。ツールが Mac 上に保存している使用量メタデータを読み取ります。アカウント作成は不要で、使用量がサーバーに送信されることもありません。
  >
  > **12 種類の AI コーディングツールをひと目で**
  > Claude Code、Codex、opencode、Kiro、Command Code、Antigravity / Gemini、Grok、JetBrains AI Assistant、DeepSeek、MiniMax、Z.ai、OpenRouter に対応しています。メニューバーには 1 つにまとめても、ツールごとに分けても表示でき、幅も選べます。グローバルショートカットを使えば、どこからでもポップオーバーを開けます。
  >
  > **確かな情報と推定を明確に区別**
  > 残り枠の割合を公開しているツールは、その値を表示します。ローカルの活動しかわからないツールは、ローカル活動として表示し、残り枠のように見せることはありません。推定値と古い値にはそれぞれ表示が付くので、どこまで確かな数値なのかがわかります。
  >
  > **上限に達する前に通知**
  > 通知のしきい値は、ツールごと、上限の期間ごとに設定できます。1日・1週間・1か月のトークン予算も設定できます。通知は macOS のほか、ご自身で設定すれば Telegram や Discord にも届きます。
  >
  > **開発の振り返りに役立つ履歴分析**
  > 7日間・月間トレンド、活動ヒートマップ、キャッシュヒット率やリクエスト単価、モデル別・プロジェクト別の内訳を表示。JSON/CSV への書き出しと、PNG の共有カードのコピーに対応しています。どちらにもプロンプト、ファイルパス、認証情報は含まれません。
  >
  > **CLI ステータスライン対応**
  > ターミナルのステータスラインにモデル名・残り枠・今日のトークン数とコストを 1 行で表示できます。
  >
  > **プライバシーを前提にした設計**
  > アカウント登録、解析データの収集、テレメトリはありません。プロンプトと応答は取り出さず、保存もしません。ブラウザの Cookie、ほかのツールのログイントークンと認証情報ファイルは読み取りません。初期設定では TokenPilot 自身がリクエストを送ることはありません。ネットワークを使うのは、ご自身のキーで有効にしたプロバイダーの API、接続確認時のステータスページ、ご自身で設定した通知だけです。macOS 27.3 以降で App Store アカウントの国が米国の場合は、カリフォルニア州の法律に従い、Apple に年齢の範囲を求めます。アカウントの国と年齢の範囲の確認は macOS が処理し、その際に Apple と通信する場合があります。TokenPilot はどちらも保存も送信もしません。
  >
  > 対応言語：日本語、英語、韓国語、中国語（簡体字・繁体字）。
  >
  > TokenPilot は独立したユーティリティです。Anthropic、OpenAI、Google、xAI、DeepSeek、Amazon、JetBrains、MiniMax、Z.ai、OpenRouter とは提携しておらず、各社の推奨や後援も受けていません。
- **新機能 (初回リリース):**
  > macOS 15 以降に対応した最初のバージョンです。12 種類の AI コーディングツールの使用量をメニューバーに表示します。変更できるグローバルショートカット、しきい値による通知、コストとキャッシュの内訳がわかる使用履歴、共有カード、JSON/CSV への書き出し、CLI のステータスラインに対応しています。ローカルファーストで、アカウント登録もテレメトリもありません。

---

## 简体中文 (`zh-Hans`)

- **名称 (30字以内):** `TokenPilot` (10)
- **副标题 (30字以内):** `菜单栏 AI 编程用量与限额监控` (16)
- **宣传文本 (170字以内):**
  > 无需打开网页控制台，直接在 macOS 菜单栏查看 Claude Code、Codex、Gemini 等 AI 编程助手的剩余额度与本地用量。只读取工具已写入你 Mac 的数据。无需账户，无遥测。 (98)
- **关键词 (100字节以内, 英文逗号分隔, 无空格):**
  ```
  Token,用量监控,剩余额度,开发者,编程助手,状态行,命令行,人工智能,配额管理
  ```
  (100 bytes)
- **描述:**
  > **在额度用完之前，先知道还剩多少。**
  >
  > TokenPilot 将你使用的 AI 编程助手剩余额度与本地使用情况直观呈现在 macOS 菜单栏中。它读取工具已写入你 Mac 本地的用量元数据，无需注册账户，也不会把用量上传到服务器。
  >
  > **一站查看 12 款 AI 编程助手**
  > 支持 Claude Code、Codex、opencode、Kiro、Command Code、Antigravity / Gemini、Grok、JetBrains AI Assistant、DeepSeek、MiniMax、Z.ai 与 OpenRouter。可合并为一个菜单栏项目，也可分开显示，宽度由你选择；在任何地方按下全局快捷键即可打开弹出窗口。
  >
  > **如实区分真实限额与本地活动**
  > 工具提供真实剩余百分比时，显示该数值；只有本地记录时，明确标注为“本地活动”，绝不伪装成官方配额。估算值和旧数据都有清晰标识。
  >
  > **触及限额之前就提醒你，而不是之后**
  > 可按提供方和限额周期设置提醒阈值，也可按日、周、月设置本地 Token 预算。支持 macOS 系统通知，以及你自行配置的 Telegram / Discord 提醒。
  >
  > **清晰的历史趋势与效率分析**
  > 提供 7 天与月度趋势图、活动热力图、缓存命中率、单次请求费用，以及按模型和项目的用量分布。支持导出 JSON / CSV，或复制已脱敏的 PNG 用量分享卡片，均不含提示词、文件路径和凭据。
  >
  > **终端里也能看**
  > 在 CLI 状态行中显示一行 TokenPilot 信息：模型、剩余额度、今日 Token 数和费用。
  >
  > **本地优先，隐私为先**
  > 无需账户，无统计分析，无遥测。不会提取或保存提示词和回复，也不读取浏览器 Cookie、其他工具的登录令牌和凭据文件。默认情况下，TokenPilot 本身不发出任何请求。只有你用自己的密钥启用的提供方 API、检查连接时的状态页面，以及你配置的提醒会使用网络。在 macOS 27.3 或更高版本上，如果你的 App Store 账户属于美国，应用会按照加利福尼亚州法律向 Apple 请求你的年龄段。账户所在国家/地区和年龄段的确认由 macOS 处理，过程中可能会与 Apple 通信。TokenPilot 不会保存或发送这两项。
  >
  > 支持英语、韩语、日语、简体中文与繁体中文。
  >
  > TokenPilot 是独立开发的工具，与 Anthropic、OpenAI、Google、xAI、DeepSeek、Amazon、JetBrains、MiniMax、Z.ai 和 OpenRouter 没有任何从属关系，也未获得其认可或赞助。
- **新功能 (首发版本):**
  > 首个版本，支持 macOS 15 及以上版本。可在菜单栏查看 12 款 AI 编程助手的用量，支持自定义全局快捷键、阈值提醒、含费用与缓存分析的用量历史、可分享的摘要卡片、JSON/CSV 导出和 CLI 状态行。一切以本地为先，无需账户，无遥测。

---

## 繁體中文 (`zh-Hant`)

- **名稱 (30字以內):** `TokenPilot` (10)
- **副標題 (30字以內):** `選單列 AI 程式設計用量監控` (15)
- **宣傳文字 (170字以內):**
  > 無需打開網頁控制台，直接在 macOS 選單列查看 Claude Code、Codex、Gemini 等 AI 程式設計助手的剩餘額度與本機用量。只讀取工具已寫入你 Mac 的資料。無需帳號，無遙測。 (100)
- **關鍵字 (100位元組以內, 英文逗號分隔, 無空格):**
  ```
  Token,用量監控,剩餘額度,開發者,程式助手,狀態列,終端機,人工智慧,配額管理
  ```
  (100 bytes)
- **描述:**
  > **在額度用完之前，先知道還剩多少。**
  >
  > TokenPilot 將 AI 程式設計助手的剩餘額度與本機使用狀況直接放進 macOS 選單列。它讀取工具已寫入你 Mac 本機的用量中繼資料，無需建立帳號，也不會把用量上傳到伺服器。
  >
  > **一眼掌握 12 款 AI 程式設計助手**
  > 支援 Claude Code、Codex、opencode、Kiro、Command Code、Antigravity / Gemini、Grok、JetBrains AI Assistant、DeepSeek、MiniMax、Z.ai 與 OpenRouter。可合併為一個選單列項目，也可分開顯示，寬度由你選擇；在任何地方按下全域快速鍵即可打開彈出式視窗。
  >
  > **如實區分真實限額與本機活動**
  > 工具提供真實剩餘百分比時，顯示該數值；只有本機記錄時，明確標示為「本機活動」，絕不偽裝成官方配額。估算值和舊資料都會清楚標註。
  >
  > **觸及限額之前就提醒你，而不是之後**
  > 可依提供方和限額週期設定提醒閾值，也可設定每日、每週、每月的本機 Token 預算。支援 macOS 通知，以及自行設定的 Telegram 或 Discord 推播。
  >
  > **完整的歷史趨勢與快取效率**
  > 提供 7 日與月度趨勢圖、活動熱力圖、快取命中率、單次請求費用，以及依模型和專案的用量分佈。支援匯出 JSON / CSV，或複製已去識別化的 PNG 分享卡片，皆不含提示詞、檔案路徑和憑證。
  >
  > **終端機裡也看得到**
  > 在 CLI 狀態列中顯示一行 TokenPilot 資訊：模型、剩餘額度、今日 Token 數和費用。
  >
  > **本機優先，重視隱私**
  > 無需帳號，無分析追蹤，無遙測。不會取出或儲存提示詞和回覆，也不讀取瀏覽器 Cookie、其他工具的登入權杖和憑證檔案。預設情況下，TokenPilot 本身不發出任何請求。只有你用自己的金鑰啟用的提供方 API、檢查連接時的狀態頁面，以及你設定的提醒會使用網路。在 macOS 27.3 或更新版本上，如果你的 App Store 帳號屬於美國，App 會依照加州法律向 Apple 詢問你的年齡層。帳號所在國家或地區和年齡層的確認由 macOS 處理，過程中可能會與 Apple 通訊。TokenPilot 不會儲存或傳送這兩項。
  >
  > 支援英語、韓語、日語、簡體中文與繁體中文。
  >
  > TokenPilot 是獨立開發的工具，與 Anthropic、OpenAI、Google、xAI、DeepSeek、Amazon、JetBrains、MiniMax、Z.ai 和 OpenRouter 沒有任何隸屬關係，也未獲得其認可或贊助。
- **新功能 (首發版本):**
  > 首個版本，支援 macOS 15 以上版本。可在選單列查看 12 款 AI 程式設計助手的用量，支援自訂全域快速鍵、閾值提醒、含費用與快取分析的用量歷史、可分享的摘要卡片、JSON/CSV 匯出和 CLI 狀態列。一切以本機為先，無需帳號，無遙測。

---

## Availability

**Minimum OS: macOS 15.0.** App Store Connect reads this from the bundle, and the description states the exact floor so buyers on macOS 14 or earlier are not surprised.

---

## Screenshots (2560×1600)

App Store Connect takes one to ten. `Scripts/generate-app-store-screenshots.py` composes four from the
debug renderer, in English and Korean, into `build/app-store/` (not committed). All values are made up.

| # | Shows | English caption | Korean caption |
|---|---|---|---|
| 1 | The popover, dark and light | See what's left before you run out | 한도가 끊기기 전에 확인하세요 |
| 2 | The popover with its rows open, so every source label shows | Every number says where it came from | 숫자마다 출처를 함께 보여 줍니다 |
| 3 | Inspector → Providers | You choose what it reads | 무엇을 읽을지 직접 고릅니다 |
| 4 | Inspector → Menu Bar | Set up the menu bar your way | 메뉴바를 원하는 모양으로 |

The app draws all four itself. 3 and 4 go through a real window, so their switches and pickers are the app's own;
the window is not in front, so a switch that is on looks grey. If you capture the screen instead, keep the
desktop, other menu bar items, usernames, and local paths out of it. With no real data, Inspector → Privacy → "Preview sample data when no
source is connected" fills the popover with values marked `MOCK`; leave the mark visible.

---

## Claims deliberately not made

- No "official quota" language for providers where TokenPilot infers from local activity.
- Grok's local reading is remaining **context window**, not subscription quota, so it is not described as a limit.
- No "track your spending" claim beyond what the assistants themselves record.
- No affiliation, endorsement, or partnership implied with any provider.
