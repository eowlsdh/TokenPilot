import Foundation

/// Action identifiers exposed in the Raycast-style Quick Command Palette (`⌘K`).
public enum QuickCommandActionID: String, CaseIterable, Equatable, Hashable, Sendable {
    case refreshAll
    case toggleFloatingHUD
    case copySummary
    case openShareCard
    case togglePin
    case toggleAlertSnooze
    case openSettingsWindow
    case switchToOverview
    case switchToHistory
    case switchToSettings
    case togglePercentDisplay
    case periodToday
    case periodLast7Days
    case periodThisMonth
}

/// A searchable quick action shown in the Quick Command Palette.
public struct QuickCommandItem: Identifiable, Equatable, Sendable {
    public let id: QuickCommandActionID
    public let titleKey: String
    public let subtitleKey: String
    public let systemImage: String
    public let shortcutHint: String?
    public let keywords: [String]

    public init(
        id: QuickCommandActionID,
        titleKey: String,
        subtitleKey: String,
        systemImage: String,
        shortcutHint: String? = nil,
        keywords: [String] = []
    ) {
        self.id = id
        self.titleKey = titleKey
        self.subtitleKey = subtitleKey
        self.systemImage = systemImage
        self.shortcutHint = shortcutHint
        self.keywords = keywords
    }
}

/// Catalog and localized filter helpers for the Quick Command Palette (`⌘K`).
public enum QuickCommandService {
    public static let standardCommands: [QuickCommandItem] = [
        QuickCommandItem(
            id: .refreshAll,
            titleKey: "Refresh all providers",
            subtitleKey: "Re-read local sources and enabled API usage",
            systemImage: "arrow.clockwise",
            shortcutHint: "⌘R",
            keywords: ["refresh", "sync", "reload", "새로고침", "업데이트"]
        ),
        QuickCommandItem(
            id: .toggleFloatingHUD,
            titleKey: "Toggle Floating HUD",
            subtitleKey: "Show or hide compact always-on-top quota pill",
            systemImage: "pip.enter",
            shortcutHint: "⌘⇧M",
            keywords: ["hud", "pip", "mini", "floating", "플로팅", "미니"]
        ),
        QuickCommandItem(
            id: .copySummary,
            titleKey: "Copy summary",
            subtitleKey: "Copy redacted today usage summary to clipboard",
            systemImage: "doc.on.doc",
            keywords: ["copy", "summary", "clipboard", "복사", "요약"]
        ),
        QuickCommandItem(
            id: .openShareCard,
            titleKey: "Share Card",
            subtitleKey: "Preview and export redacted PNG card for X / Threads",
            systemImage: "photo.on.rectangle.angled",
            keywords: ["share", "card", "png", "x", "threads", "공유", "카드"]
        ),
        QuickCommandItem(
            id: .togglePin,
            titleKey: "Pin or unpin popover",
            subtitleKey: "Keep the menu bar popover pinned open on desktop",
            systemImage: "pin",
            shortcutHint: "⌘P",
            keywords: ["pin", "unpin", "keep", "고정"]
        ),
        QuickCommandItem(
            id: .toggleAlertSnooze,
            titleKey: "Pause or resume alerts",
            subtitleKey: "Snooze capacity alerts for 1 hour or resume now",
            systemImage: "bell.badge",
            keywords: ["alert", "snooze", "mute", "알림", "일시중지"]
        ),
        QuickCommandItem(
            id: .openSettingsWindow,
            titleKey: "Open in Window",
            subtitleKey: "Open full Preferences sidebar window",
            systemImage: "macwindow.badge.plus",
            shortcutHint: "⌘,",
            keywords: ["window", "preferences", "settings", "설정", "창"]
        ),
        QuickCommandItem(
            id: .switchToOverview,
            titleKey: "Overview",
            subtitleKey: "Switch to capacity cockpit overview screen",
            systemImage: "gauge.with.dots.needle.67percent",
            shortcutHint: "⌘1",
            keywords: ["overview", "home", "개요"]
        ),
        QuickCommandItem(
            id: .switchToHistory,
            titleKey: "History",
            subtitleKey: "Switch to usage trends, heatmap, and forecast",
            systemImage: "chart.xyaxis.line",
            shortcutHint: "⌘2",
            keywords: ["history", "trends", "forecast", "heatmap", "기록", "추세", "예측"]
        ),
        QuickCommandItem(
            id: .switchToSettings,
            titleKey: "Settings",
            subtitleKey: "Switch to sources, alerts, and privacy settings",
            systemImage: "slider.horizontal.3",
            shortcutHint: "⌘3",
            keywords: ["settings", "sources", "providers", "설정"]
        ),
        QuickCommandItem(
            id: .togglePercentDisplay,
            titleKey: "Toggle remaining vs used percent",
            subtitleKey: "Switch between % left and % used display mode",
            systemImage: "percent",
            keywords: ["percent", "remaining", "used", "남음", "사용"]
        ),
        QuickCommandItem(
            id: .periodToday,
            titleKey: "Today",
            subtitleKey: "Filter History analytics to today's usage",
            systemImage: "calendar",
            keywords: ["today", "오늘"]
        ),
        QuickCommandItem(
            id: .periodLast7Days,
            titleKey: "Last 7 days",
            subtitleKey: "Filter History analytics to the trailing 7 days",
            systemImage: "calendar",
            keywords: ["week", "7d", "7일", "주간"]
        ),
        QuickCommandItem(
            id: .periodThisMonth,
            titleKey: "This month",
            subtitleKey: "Filter History analytics to the current calendar month",
            systemImage: "calendar",
            keywords: ["month", "이번 달", "월간"]
        )
    ]

    public static func filter(
        query: String,
        items: [QuickCommandItem] = standardCommands,
        localizedTitle: (String) -> String,
        localizedSubtitle: (String) -> String
    ) -> [QuickCommandItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return items }
        return items.filter { item in
            let title = localizedTitle(item.titleKey).lowercased()
            let subtitle = localizedSubtitle(item.subtitleKey).lowercased()
            return title.contains(trimmed) ||
                subtitle.contains(trimmed) ||
                item.titleKey.lowercased().contains(trimmed) ||
                item.subtitleKey.lowercased().contains(trimmed) ||
                item.keywords.contains(where: { $0.lowercased().contains(trimmed) })
        }
    }
}
