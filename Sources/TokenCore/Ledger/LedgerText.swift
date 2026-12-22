import Foundation

/// Strings for the Ledger shell. The old screens keep using the string catalog; these live here
/// so the new popover does not depend on a 6,000-line catalog entry per label.
/// Korean and English are authored; ja / zh-Hans / zh-Hant fall back to English for now
/// (docs/redesign-v2/03-design-ledger.md, "남은 일").
public enum LedgerL10n {
    static func effective(_ language: TokenPilotLanguage) -> TokenPilotLanguage {
        switch language {
        case .system:
            let code = Locale.preferredLanguages.first ?? "en"
            if code.hasPrefix("ko") { return .ko }
            if code.hasPrefix("ja") { return .ja }
            if code.hasPrefix("zh-Hant") || code.hasPrefix("zh-HK") || code.hasPrefix("zh-TW") { return .zhHant }
            if code.hasPrefix("zh") { return .zhHans }
            return .en
        default:
            return language
        }
    }

    public static func text(_ key: String, _ language: TokenPilotLanguage) -> String {
        let effective = effective(language)
        switch effective {
        case .ko:
            return ko[key] ?? en[key] ?? key
        case .en:
            return en[key] ?? key
        default:
            // New shell strings exist in ko/en. Old token nouns ("Refresh", "Settings") fall
            // through to the shared localizer so Japanese/Chinese readers still see their language.
            return en[key] ?? TokenPilotLocalizer.localized(key, language: effective)
        }
    }

    public static func format(_ key: String, _ language: TokenPilotLanguage, _ args: CVarArg...) -> String {
        String(format: text(key, language), arguments: args)
    }

    static let ko: [String: String] = [
        // Board
        "board.constrained": "가장 빡빡한 한도",
        "hero.remaining": "%@ 남음",
        "hero.used": "%@ 사용",
        "hero.elapsed": "시간 %d%% 지남",
        "board.providers": "공급자",
        "board.today": "오늘",
        "board.history": "이력…",
        "board.settings": "설정",
        "board.refresh": "새로고침",
        "board.remaining": "남음",
        "board.used": "사용",
        "board.tok": "토큰",
        "board.cache": "캐시",
        "board.requests": "요청",
        "board.cost": "비용",
        "board.noProviders": "아직 연결된 공급자가 없습니다",
        "board.noProvidersHint": "쓰고 있는 AI 도구의 기록 폴더를 고르거나 API 키를 저장하면 한도와 사용량이 여기에 나옵니다. 대화 내용은 저장하지 않습니다.",
        "board.checking": "사용량 기록을 찾는 중…",
        "board.openProviders": "공급자 설정 열기",
        "board.otherWindows": "다른 값",
        "board.legendElapsed": "세로 눈금 = 창 경과 시간",
        "board.expand": "자세히",
        "board.collapse": "접기",
        "board.noValue": "값 없음",
        "board.unusedHint": "리셋 %@ 전 · %2$d%% 남음. 쓸 수 있는 여유가 있습니다.",
        "board.providerEmpty": "한도 정보 없음",
        "board.todayTokens": "오늘 %@ 토큰",
        "board.failed": "실패",

        // Pace and reset sentences
        "pace.exhausted": "소진됨 · %@ 후 리셋",
        "pace.exhaustedNoReset": "소진됨",
        "pace.runsOut": "이대로면 %@ 후 소진 (추정)",
        "pace.tight": "리셋 직전 소진 위험 (추정)",
        "pace.holds": "리셋까지 유지 (추정)",
        "reset.in": "%@ 뒤 리셋",
        "reset.anyMoment": "곧 리셋",
        "reset.none": "리셋 정보 없음",

        // Source badges
        "source.provider": "provider 보고",
        "source.local": "로컬 활동",
        "source.experimental": "실험적 연결",
        "source.bridge": "브리지",
        "source.manual": "직접 입력",
        "source.estimate": "추정",
        "source.none": "값 없음",
        "fresh.fresh": "최신",
        "fresh.stale": "오래된 값",
        "fresh.unavailable": "값 없음",

        // Inspector tabs
        "tab.usage": "사용량",
        "tab.providers": "공급자",
        "tab.alerts": "알림",
        "tab.menuBar": "메뉴바",
        "tab.general": "일반",
        "tab.privacy": "개인정보",

        // Inspector — usage
        "usage.period.today": "오늘",
        "usage.period.7d": "최근 7일",
        "usage.period.month": "이번 달",
        "usage.tokens": "토큰",
        "usage.cost": "비용 (추정)",
        "usage.requests": "요청",
        "usage.byModel": "모델별",
        "usage.byProvider": "공급자별",
        "usage.empty": "이 기간에 기록된 사용량이 없습니다.",
        "usage.input": "입력",
        "usage.output": "출력",
        "usage.cache": "캐시",
        "usage.coverage": "기록 시작",
        "usage.exportHint": "원본 이벤트는 로컬에만 저장됩니다. 대화 내용·경로는 내보내지 않습니다.",

        // Inspector — providers
        "providers.enabled": "켜짐",
        "providers.disabled": "꺼짐",
        "providers.status": "상태",
        "providers.source": "소스",
        "providers.actions": "작업",
        "providers.apiKey": "API 키",
        "providers.apiKeySaved": "저장됨",
        "providers.apiKeyMissing": "저장 안 됨",
        "providers.save": "저장",
        "providers.delete": "삭제",
        "providers.chooseFolder": "폴더 선택…",
        "providers.clearFolder": "지우기",
        "providers.check": "연결 확인",
        "providers.checkAll": "모두 확인",
        "providers.hint": "각 도구가 이미 남기는 사용량 메타데이터만 꺼냅니다. 프롬프트와 응답은 저장하지 않습니다.",
        "providers.keyPlaceholder": "API 키를 붙여넣기",
        "providers.folder": "폴더",

        // Inspector — alerts
        "alerts.global": "알림 사용",
        "alerts.macOS": "macOS 알림",
        "alerts.permission": "macOS 알림 권한",
        "alerts.permission.request": "권한 요청",
        "alerts.permission.requestHint": "허용하기 전에는 macOS 알림이 오지 않습니다.",
        "alerts.permission.granted": "허용됨",
        "alerts.permission.denied": "거부됨",
        "alerts.permission.deniedHint": "시스템 설정 → 알림 → TokenPilot에서 허용할 수 있습니다.",
        "alerts.telegram": "Telegram",
        "alerts.discord": "Discord",
        "alerts.thresholds": "임계값",
        "alerts.reset": "리셋",
        "alerts.snoozed": "알림이 잠시 꺼져 있습니다",
        "alerts.resume": "알림 다시 켜기",
        "alerts.snooze": "1시간 끄기",
        "alerts.hint": "한도가 설정한 비율에 닿거나 리셋될 때 알려줍니다. 같은 창에 같은 임계값은 한 번만 보냅니다.",
        "alerts.noProviders": "알림을 받을 한도가 아직 없습니다.",
        "alerts.channels": "알림 채널",
        "pace.short.holds": "여유",
        "pace.short.tight": "빠듯",
        "pace.short.risk": "소진 위험",

        // Inspector — menu bar
        "menubar.style": "표시 방식",
        "menubar.grouping": "배치",
        "menubar.primary": "주 표시",
        "menubar.width": "너비",
        "menubar.trend": "추세 표시",
        "menubar.hotkey": "전역 단축키",
        "menubar.preview": "미리보기",
        "menubar.showSecondary": "두 번째 공급자 표시",
        "menubar.metrics": "표시할 공급자",
        "menubar.highestRisk": "가장 위험한 공급자",
        "menubar.combined": "합치기",
        "menubar.separate": "나누기",

        // Inspector — general
        "general.language": "언어",
        "general.language.system": "시스템 기본",
        "general.launchAtLogin": "로그인 시 시작",
        "general.refreshInterval": "새로고침 간격",
        "general.refreshIntervalValue": "%d초",
        "general.percentDisplay": "비율 표시",
        "general.percentRemaining": "남은 비율",
        "general.percentUsed": "사용한 비율",
        "general.currency": "통화",
        "general.backgroundNote": "메뉴바와 팝오버는 로컬 데이터만 읽습니다. 별도 DB·서버가 없습니다.",
        "general.advanced": "고급",
        "general.legacySettings": "고급 설정 열기",
        "general.legacyHistory": "기록·내보내기 열기",
        "general.legacyHint": "예산, 상태줄 설치, 실험 기능, 내보내기, 히트맵은 따로 열리는 창에 있습니다.",

        // Inspector — privacy
        "privacy.title": "무엇을 읽고 무엇을 보내지 않는가",
        "privacy.reads": "읽는 것: 각 도구가 이미 남기는 사용량 메타데이터(토큰 수·요청 수·시각·모델·한도 비율)와, 저장한 경우에만 로컬 한도 이력.",
        "privacy.never": "프롬프트·응답 본문은 꺼내거나 저장하지 않습니다. 브라우저 쿠키와 다른 앱의 키체인 항목은 읽지 않습니다. OAuth 토큰과 자격증명 파일도 기본값에서는 읽지 않습니다.",
        "privacy.optIn": "예외: 직접 동의하고 켠 사용량 조회(Claude·Codex·Grok·OpenCode Go·Kiro)는 해당 도구가 저장한 로그인 토큰이나 키를 읽습니다. 그 공급자에게 사용량이나 요금제를 묻는 데만 쓰고, 메모리에만 둡니다.",
        "privacy.network": "네트워크: API 키를 저장한 공급자의 잔액·사용량 조회, 연결을 모두 확인할 때의 상태 페이지, 직접 켠 사용량 조회·Codex 한도 힌트·알림(Telegram·Discord)만. 기본값은 바깥으로 나가는 요청 없음.",
        "privacy.telemetry": "계정·분석·텔레메트리 없음.",
        "privacy.dataFolder": "앱 데이터 폴더 열기",
        "privacy.version": "버전",

        // Common
        "common.on": "켜짐",
        "common.off": "꺼짐",
        "common.close": "닫기",
        "common.copy": "복사",
        "common.copied": "복사됨",
        "menubar.style.detailed": "자세히",
        "menubar.style.compact": "간단히",
        "menubar.style.metrics": "공급자별",
        "menubar.style.icon": "아이콘만",
        "menubar.width.full": "전체",
        "menubar.width.standard": "표준",
        "menubar.width.narrow": "좁게",
        "menubar.trend.sparkline": "추세선",
        "menubar.trend.bar": "막대",
        "menubar.trend.off": "끔",
    ]

    static let en: [String: String] = [
        "board.constrained": "tightest limit",
        "hero.remaining": "left in %@",
        "hero.used": "used of %@",
        "hero.elapsed": "%d%% of the time gone",
        "board.providers": "Providers",
        "board.today": "Today",
        "board.history": "Usage…",
        "board.settings": "Settings",
        "board.refresh": "Refresh",
        "board.remaining": "left",
        "board.used": "used",
        "board.tok": "tokens",
        "board.cache": "cache",
        "board.requests": "requests",
        "board.cost": "cost",
        "board.noProviders": "No providers connected yet",
        "board.noProvidersHint": "Choose the folder your AI tool writes to, or save an API key, and its limits and usage show up here. Conversations are never stored.",
        "board.checking": "Looking for usage records…",
        "board.openProviders": "Open provider settings",
        "board.otherWindows": "Other values",
        "board.legendElapsed": "Tick = elapsed time in window",
        "board.expand": "Details",
        "board.collapse": "Collapse",
        "board.noValue": "No value",
        "board.unusedHint": "Resets in %@ · %2$d%% unused. Some of it is still there to use.",
        "board.providerEmpty": "No limit information",
        "board.todayTokens": "%@ tokens today",
        "board.failed": "failed",

        "pace.exhausted": "Exhausted · resets in %@",
        "pace.exhaustedNoReset": "Exhausted",
        "pace.runsOut": "At this pace, empty in %@ (est.)",
        "pace.tight": "Projected to run out before reset (est.)",
        "pace.holds": "Holds until reset (est.)",
        "reset.in": "Resets in %@",
        "reset.anyMoment": "Resets any moment",
        "reset.none": "No reset reported",

        "source.provider": "provider reported",
        "source.local": "local activity",
        "source.experimental": "experimental",
        "source.bridge": "bridge",
        "source.manual": "manual",
        "source.estimate": "estimated",
        "source.none": "no value",
        "fresh.fresh": "fresh",
        "fresh.stale": "stale",
        "fresh.unavailable": "unavailable",

        "tab.usage": "Usage",
        "tab.providers": "Providers",
        "tab.alerts": "Alerts",
        "tab.menuBar": "Menu Bar",
        "tab.general": "General",
        "tab.privacy": "Privacy",

        "usage.period.today": "Today",
        "usage.period.7d": "Last 7 days",
        "usage.period.month": "This month",
        "usage.tokens": "Tokens",
        "usage.cost": "Cost (est.)",
        "usage.requests": "Requests",
        "usage.byModel": "By model",
        "usage.byProvider": "By provider",
        "usage.empty": "No usage recorded for this period.",
        "usage.input": "Input",
        "usage.output": "Output",
        "usage.cache": "Cache",
        "usage.coverage": "History since",
        "usage.exportHint": "Raw events stay on this Mac. Prompts and paths are never exported.",

        "providers.enabled": "On",
        "providers.disabled": "Off",
        "providers.status": "Status",
        "providers.source": "Source",
        "providers.actions": "Actions",
        "providers.apiKey": "API key",
        "providers.apiKeySaved": "Saved",
        "providers.apiKeyMissing": "Not saved",
        "providers.save": "Save",
        "providers.delete": "Delete",
        "providers.chooseFolder": "Choose folder…",
        "providers.clearFolder": "Clear",
        "providers.check": "Check connection",
        "providers.checkAll": "Check all",
        "providers.hint": "Takes only the usage metadata each tool already writes. Prompts and responses are never stored.",
        "providers.keyPlaceholder": "Paste an API key",
        "providers.folder": "Folder",

        "alerts.global": "Alerts",
        "alerts.macOS": "macOS notifications",
        "alerts.permission": "macOS permission",
        "alerts.permission.request": "Request permission",
        "alerts.permission.requestHint": "macOS shows no alerts until you allow them.",
        "alerts.permission.granted": "Allowed",
        "alerts.permission.denied": "Denied",
        "alerts.permission.deniedHint": "Allow it in System Settings → Notifications → TokenPilot.",
        "alerts.telegram": "Telegram",
        "alerts.discord": "Discord",
        "alerts.thresholds": "Thresholds",
        "alerts.reset": "Reset",
        "alerts.snoozed": "Alerts are paused",
        "alerts.resume": "Resume alerts",
        "alerts.snooze": "Pause 1 hour",
        "alerts.hint": "Tell me when a limit reaches a threshold or resets. The same threshold of the same window fires once.",
        "alerts.noProviders": "No limits to alert on yet.",
        "alerts.channels": "Channels",
        "pace.short.holds": "Headroom",
        "pace.short.tight": "Tight",
        "pace.short.risk": "At risk",

        "menubar.style": "Display",
        "menubar.grouping": "Grouping",
        "menubar.primary": "Primary",
        "menubar.width": "Width",
        "menubar.trend": "Trend",
        "menubar.hotkey": "Global shortcut",
        "menubar.preview": "Preview",
        "menubar.showSecondary": "Show second provider",
        "menubar.metrics": "Providers shown",
        "menubar.highestRisk": "Highest risk provider",
        "menubar.combined": "Combined",
        "menubar.separate": "Separate",

        "general.language": "Language",
        "general.language.system": "System default",
        "general.launchAtLogin": "Open at login",
        "general.refreshInterval": "Refresh interval",
        "general.refreshIntervalValue": "%d s",
        "general.percentDisplay": "Show percentages as",
        "general.percentRemaining": "Remaining",
        "general.percentUsed": "Used",
        "general.currency": "Currency",
        "general.backgroundNote": "The menu bar and popover read local data only. No database, no server.",
        "general.advanced": "Advanced",
        "general.legacySettings": "Open advanced settings",
        "general.legacyHistory": "Open history & export",
        "general.legacyHint": "Budget, statusline install, experimental options, export and the heatmap open in their own windows.",

        "privacy.title": "What is read, and what never leaves",
        "privacy.reads": "Reads: usage metadata each tool already writes (token and request counts, timestamps, models, limit percentages) and, if kept, local limit history.",
        "privacy.never": "Prompts and responses are never extracted or stored. Browser cookies and other apps' keychain items are never read. OAuth tokens and credential files are not read by default.",
        "privacy.optIn": "Exception: usage lookups you turn on with your consent (Claude, Codex, Grok, OpenCode Go, Kiro) read the sign-in token or key that tool saved. It is sent only to that provider, to ask for your usage or plan, and stays in memory.",
        "privacy.network": "Network: balance and usage lookups for providers whose API key you saved, status pages when you check all connections, and the usage lookups, Codex limit hints and alerts (Telegram, Discord) you turned on. No outbound request by default.",
        "privacy.telemetry": "No account, no analytics, no telemetry.",
        "privacy.dataFolder": "Open app data folder",
        "privacy.version": "Version",

        "common.on": "On",
        "common.off": "Off",
        "common.close": "Close",
        "common.copy": "Copy",
        "common.copied": "Copied",
        "menubar.style.detailed": "Detailed",
        "menubar.style.compact": "Compact",
        "menubar.style.metrics": "Provider metrics",
        "menubar.style.icon": "Icon only",
        "menubar.width.full": "Full",
        "menubar.width.standard": "Standard",
        "menubar.width.narrow": "Narrow",
        "menubar.trend.sparkline": "Sparkline",
        "menubar.trend.bar": "Bar",
        "menubar.trend.off": "Off",
    ]
}
