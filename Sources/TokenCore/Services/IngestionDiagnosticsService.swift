import Foundation

public struct ProviderIngestionDiagnostic: Codable, Equatable, Sendable {
    public var provider: Provider
    public var isEnabled: Bool
    public var freshness: ProviderFreshnessState
    public var quotaSource: String
    public var tokenSource: String
    public var hasQuotaWindow: Bool
    public var primaryUsedPercent: Int?
    public var todayTokens: Int
    public var retainedEventCount: Int
    public var updatedAt: Date?
    public var summary: String
    public var recoveryHint: String?

    public init(
        provider: Provider,
        isEnabled: Bool,
        freshness: ProviderFreshnessState,
        quotaSource: String,
        tokenSource: String,
        hasQuotaWindow: Bool,
        primaryUsedPercent: Int?,
        todayTokens: Int,
        retainedEventCount: Int,
        updatedAt: Date?,
        summary: String,
        recoveryHint: String?
    ) {
        self.provider = provider
        self.isEnabled = isEnabled
        self.freshness = freshness
        self.quotaSource = quotaSource
        self.tokenSource = tokenSource
        self.hasQuotaWindow = hasQuotaWindow
        self.primaryUsedPercent = primaryUsedPercent
        self.todayTokens = todayTokens
        self.retainedEventCount = retainedEventCount
        self.updatedAt = updatedAt
        self.summary = summary
        self.recoveryHint = recoveryHint
    }
}

public enum IngestionDiagnosticsService {
    public static func diagnose(
        snapshots: [ProviderSnapshot],
        sources: [ProviderDataSource],
        settings: AppSettings,
        now: Date = Date()
    ) -> [ProviderIngestionDiagnostic] {
        let snapshotsByProvider = Dictionary(uniqueKeysWithValues: snapshots.map { ($0.provider, $0) })
        let sourcesByProvider = Dictionary(uniqueKeysWithValues: sources.map { ($0.provider, $0) })

        return Provider.allCases.map { provider in
            let isEnabled = settings.isProviderEnabled(provider)
            guard isEnabled else {
                return ProviderIngestionDiagnostic(
                    provider: provider,
                    isEnabled: false,
                    freshness: .disconnected,
                    quotaSource: "none",
                    tokenSource: "none",
                    hasQuotaWindow: false,
                    primaryUsedPercent: nil,
                    todayTokens: 0,
                    retainedEventCount: 0,
                    updatedAt: nil,
                    summary: "Disabled",
                    recoveryHint: nil
                )
            }

            let snapshot = snapshotsByProvider[provider]
            let source = sourcesByProvider[provider]
            let freshness = snapshot?.freshnessState(now: now) ?? .disconnected
            let hasQuotaWindow = snapshot.map {
                $0.fiveHour != nil || $0.weekly != nil || $0.monthly != nil || $0.dailyRequestsPercent != nil || $0.balance != nil
            } ?? false

            let quotaSource = resolvedQuotaSource(provider: provider, snapshot: snapshot)
            let tokenSource = resolvedTokenSource(provider: provider, snapshot: snapshot)
            let rawSummary = snapshot?.statusMessage ?? source?.statusMessage ?? "No data captured yet"
            let summary = TokenPilotPrivacyRedactor.redact(rawSummary)
            let hint = recoveryHint(
                provider: provider,
                snapshot: snapshot,
                source: source,
                freshness: freshness,
                hasQuotaWindow: hasQuotaWindow,
                settings: settings
            ).map(TokenPilotPrivacyRedactor.redact)

            return ProviderIngestionDiagnostic(
                provider: provider,
                isEnabled: true,
                freshness: freshness,
                quotaSource: quotaSource,
                tokenSource: tokenSource,
                hasQuotaWindow: hasQuotaWindow,
                primaryUsedPercent: snapshot?.primaryUsedPercent,
                todayTokens: snapshot?.todayTokens ?? 0,
                retainedEventCount: snapshot?.events.count ?? 0,
                updatedAt: snapshot?.updatedAt,
                summary: summary,
                recoveryHint: hint
            )
        }
    }

    public static func formatTextReport(
        _ diagnostics: [ProviderIngestionDiagnostic],
        now: Date = Date()
    ) -> String {
        var lines: [String] = []
        lines.append("TokenPilot · Ingestion Diagnostics (\(isoTimestamp(now)))")
        lines.append("")

        for item in diagnostics {
            let name = item.provider.displayName
            if !item.isEnabled {
                lines.append("- \(name): disabled")
                continue
            }

            let quotaText = item.primaryUsedPercent.map { "\($0)% via \(item.quotaSource)" }
                ?? (item.hasQuotaWindow ? "available via \(item.quotaSource)" : "none")
            let tokenText = item.todayTokens > 0 || item.retainedEventCount > 0
                ? "\(TokenPilotFormatters.compactNumber(item.todayTokens)) today (\(item.retainedEventCount) events) via \(item.tokenSource)"
                : "none"
            lines.append("- \(name) [\(item.freshness.rawValue)] · quota: \(quotaText) · tokens: \(tokenText)")
            lines.append("  status: \(item.summary)")
            if let hint = item.recoveryHint {
                lines.append("  hint: \(hint)")
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func resolvedQuotaSource(provider: Provider, snapshot: ProviderSnapshot?) -> String {
        guard let snapshot else { return "none" }
        let hasWindow = snapshot.fiveHour != nil || snapshot.weekly != nil || snapshot.monthly != nil || snapshot.dailyRequestsPercent != nil || snapshot.balance != nil
        guard hasWindow else { return "none" }

        if let windowID = snapshot.fiveHour?.providerWindowID ?? snapshot.weekly?.providerWindowID {
            if windowID.contains("oauth-experimental") { return "\(provider.rawValue)-oauth-probe" }
            if windowID.contains("opencode") { return "opencode-rate-limit" }
        }

        switch (provider, snapshot.dataSource) {
        case (.claude, .officialStatusline): return "claude-statusline"
        case (.codex, .webUsage): return "codex-app-server"
        case (.codex, .localLog): return "codex-session-rate-limits"
        case (.codex, .manual): return "codex-manual"
        case (.gemini, .officialStatusline): return "antigravity-statusline"
        case (.deepseek, .officialTelemetry): return "deepseek-api"
        case (_, .localLog): return "\(provider.rawValue)-local-limits"
        default: return snapshot.dataSource.rawValue
        }
    }

    private static func resolvedTokenSource(provider: Provider, snapshot: ProviderSnapshot?) -> String {
        guard let snapshot else { return "none" }
        if let dominant = snapshot.events.last?.source, !dominant.isEmpty {
            return dominant
        }
        if snapshot.todayTokens > 0 {
            switch snapshot.dataSource {
            case .officialStatusline: return "\(provider.rawValue)-statusline"
            case .localLog: return "\(provider.rawValue)-local-log"
            default: return snapshot.dataSource.rawValue
            }
        }
        return "none"
    }

    private static func recoveryHint(
        provider: Provider,
        snapshot: ProviderSnapshot?,
        source: ProviderDataSource?,
        freshness: ProviderFreshnessState,
        hasQuotaWindow: Bool,
        settings: AppSettings
    ) -> String? {
        if source?.status == .permissionDenied {
            return "Grant folder read access in Settings > Data Sources."
        }
        switch provider {
        case .claude:
            if !hasQuotaWindow && (snapshot?.todayTokens ?? 0) == 0 {
                return "Install the Claude Code statusline bridge or allow ~/.claude/projects access."
            }
            if !hasQuotaWindow {
                return "Local tokens connected; install the Claude statusline bridge for 5h/7d quota windows."
            }
        case .codex:
            if !hasQuotaWindow, ProviderSourceAccess.isSandboxed {
                return "Start a fresh Codex session."
            }
            if !hasQuotaWindow && !settings.codexManual.webConnectorEnabled {
                return "Enable Codex app-server limit hints in Settings or start a fresh Codex session."
            }
            if (snapshot?.todayTokens ?? 0) == 0 && (snapshot?.events.isEmpty ?? true) {
                return "No Codex session JSONL usage found in the recent window."
            }
        case .gemini:
            if freshness == .disconnected || (snapshot?.todayTokens ?? 0) == 0 && snapshot?.contextWindowUsedPercent == nil {
                return "Install the Antigravity/Gemini statusline bridge in Settings > Data Sources."
            }
        case .opencode:
            if freshness == .disconnected {
                return "Ensure ~/.local/share/opencode database is readable."
            }
        default:
            break
        }
        return nil
    }

    private static func isoTimestamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }
}
