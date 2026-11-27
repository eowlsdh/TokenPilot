import AppIntents
import AppKit
import Foundation
import TokenCore

@available(macOS 13.0, *)
struct CheckAIQuotaIntent: AppIntent {
    static let title: LocalizedStringResource = "Check AI Coding Quota"
    static let description = IntentDescription("Reads local TokenPilot quota status without exposing credentials, paths, or prompts.")

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let settings = TokenPilotSettingsStore().load()
        let language = settings.localization.language
        let snapshot = StatuslineSnapshotStore().load()
        let now = Date()

        let freshWindows = (snapshot?.windows ?? []).filter { window in
            settings.enabledProviders.contains(window.provider) &&
            now.timeIntervalSince(window.observedAt) <= window.maximumAgeSeconds
        }

        let summary: String
        if freshWindows.isEmpty {
            summary = TokenPilotLocalizer.localized("No capacity signals yet", language: language)
        } else {
            summary = freshWindows
                .prefix(4)
                .map { window in
                    let name = TokenPilotLocalizer.localized(window.provider.displayName, language: language)
                    let value = max(0, 100 - window.usedPercent)
                    return "\(name): \(value)%"
                }
                .joined(separator: " · ")
        }

        return .result(value: summary, dialog: IntentDialog(stringLiteral: summary))
    }
}

@available(macOS 13.0, *)
struct GetTodayUsageSummaryIntent: AppIntent {
    static let title: LocalizedStringResource = "Get Today's AI Usage"
    static let description = IntentDescription("Summarizes today's locally stored TokenPilot usage.")

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let settings = TokenPilotSettingsStore().load()
        let events = UsageHistoryStore().loadEvents()
        let summary = TokenPilotCLIService.summaryText(
            events: events,
            enabledProviders: settings.enabledProviders,
            language: settings.localization.language,
            period: .today
        )
        return .result(value: summary, dialog: IntentDialog(stringLiteral: summary))
    }
}

@available(macOS 13.0, *)
struct CopyTodayUsageSummaryIntent: AppIntent {
    static let title: LocalizedStringResource = "Copy AI Usage Summary"
    static let description = IntentDescription("Copies today's redacted AI usage summary to the clipboard.")

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let settings = TokenPilotSettingsStore().load()
        let events = UsageHistoryStore().loadEvents()
        let summary = TokenPilotCLIService.summaryText(
            events: events,
            enabledProviders: settings.enabledProviders,
            language: settings.localization.language,
            period: .today
        )
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(summary, forType: .string)
        let confirmation = TokenPilotLocalizer.localized("Copied.", language: settings.localization.language)
        return .result(value: summary, dialog: IntentDialog(stringLiteral: confirmation))
    }
}

@available(macOS 13.0, *)
struct TokenPilotShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CheckAIQuotaIntent(),
            phrases: [
                "Check AI quota with \(.applicationName)",
                "Check coding limits in \(.applicationName)"
            ],
            shortTitle: "Check Quota",
            systemImageName: "gauge.with.dots.needle.67percent"
        )
        AppShortcut(
            intent: GetTodayUsageSummaryIntent(),
            phrases: [
                "Get today's AI usage in \(.applicationName)",
                "Show token summary from \(.applicationName)"
            ],
            shortTitle: "Today's Usage",
            systemImageName: "chart.bar.xaxis"
        )
        AppShortcut(
            intent: CopyTodayUsageSummaryIntent(),
            phrases: [
                "Copy AI usage summary from \(.applicationName)"
            ],
            shortTitle: "Copy Usage",
            systemImageName: "doc.on.doc"
        )
    }
}
