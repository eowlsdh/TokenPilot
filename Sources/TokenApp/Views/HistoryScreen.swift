import SwiftUI
import TokenCore

private enum HistorySourceLabelFormatter {
    static func localizationKey(for source: UsageDataSource) -> String {
        localizationKey(for: source.rawValue)
    }

    static func localizationKey(for source: String) -> String {
        switch source.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "officialstatusline", "official statusline":
            return "source.officialStatusline"
        case "officialtelemetry", "official telemetry":
            return "source.officialTelemetry"
        case "webusage", "web usage", "limit hints":
            return "source.limitHints"
        case "locallog", "local log":
            return "source.localLog"
        case "manual", "manual entry":
            return "source.manual"
        case "estimated", "est.":
            return "source.estimated"
        case "mock", "debug-fixture", "debug fixture":
            return "source.mock"
        default:
            return "source.unknown"
        }
    }
}

/// The event-scanning values one History body pass needs, computed once.
private struct HistoryDerived {
    let monthlyTrend: [MonthlyUsageBar]
    let requestHistoryTrend: RequestHistoryTrend
    let hourlyActivity: HourlyActivitySummary
    let fiveHourBlocks: [FiveHourUsageBlock]
    let cacheEfficiency: CacheEfficiencySummary
    let providerCacheEfficiency: ProviderCacheEfficiencySummary
    let costEfficiency: CostEfficiencySummary
    let spendForecast: SpendForecastSummary
    let budgetHistoryTrend: BudgetHistoryTrend

    @MainActor
    init(model: TokenPilotViewModel) {
        monthlyTrend = model.monthlyTrend
        requestHistoryTrend = model.requestHistoryTrend
        hourlyActivity = model.hourlyActivity
        fiveHourBlocks = model.fiveHourBlocks
        cacheEfficiency = model.cacheEfficiency
        providerCacheEfficiency = model.providerCacheEfficiency
        costEfficiency = model.costEfficiency
        spendForecast = model.spendForecast
        budgetHistoryTrend = model.budgetHistoryTrend
    }
}

struct HistoryScreen: View {
    @ObservedObject var model: TokenPilotViewModel

    private var hasCapacitySignals: Bool {
        !model.capacityPresentations.isEmpty || !model.limitHistorySamples.isEmpty
    }

    private var capacitySignalCount: Int {
        model.capacityPresentations.count + model.limitHistorySamples.count
    }

    /// Group badges show how much is folded away, so a collapsed group never hides its own weight.
    private func trendCardCount(_ derived: HistoryDerived) -> Int {
        var count = 1 // the heatmap always renders
        if model.historyUsage.sevenDayBars.contains(where: { $0.tokens > 0 }) { count += 1 }
        if derived.monthlyTrend.contains(where: { $0.tokens > 0 }) { count += 1 }
        if derived.requestHistoryTrend.totalRequests > 0 { count += 1 }
        if derived.hourlyActivity.buckets.contains(where: { $0.tokens > 0 }) { count += 1 }
        if !derived.fiveHourBlocks.isEmpty { count += 1 }
        return count
    }

    private func efficiencyCardCount(_ derived: HistoryDerived) -> Int {
        var count = 0
        if derived.spendForecast.hasForecast { count += 1 }
        if derived.cacheEfficiency.hasCacheActivity { count += 1 }
        if derived.providerCacheEfficiency.hasAnyActivity { count += 1 }
        if derived.costEfficiency.hasAnyActivity { count += 1 }
        if derived.budgetHistoryTrend.days.contains(where: { $0.hasActivity }) { count += 1 }
        return count
    }

    private var breakdownCardCount: Int {
        var count = 1 // the timeline always renders
        if !model.historyUsage.modelBreakdown.isEmpty { count += 1 }
        if !model.historyUsage.projectBreakdown.isEmpty { count += 1 }
        return count
    }

    var body: some View {
        // Read once per pass. Each of these rescans the period's events, and the card counts and the
        // cards themselves read them again — three or four full scans each, on every publish.
        let derived = HistoryDerived(model: model)

        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: TokenPilotDesign.sectionSpacing) {
                TokenPilotSectionHeader(
                    title: model.t("Usage events"),
                    subtitle: model.t("Token totals come only from stored usage events."),
                    systemImage: "doc.text.magnifyingglass"
                )
                .accessibilityAddTraits(.isHeader)

                CockpitPeriodSwitcher(
                    selection: Binding(
                        get: { model.selectedHistoryPeriod },
                        set: { model.selectHistoryPeriod($0) }
                    )
                ) { current, select in
                    ForEach(HistoryPeriod.allCases) { period in
                        CockpitPeriodButton(
                            title: model.t(period.label),
                            isSelected: current == period,
                            action: { select(period) }
                        )
                    }
                }
                .accessibilityLabel(model.t("Period"))

                if model.availableHistoryProviders.count > 1 || model.selectedHistoryProvider != nil {
                    historyProviderFilterBar
                }

                if model.historyUsage.events.isEmpty {
                    HistoryEmptyState(hasLimitSignals: hasCapacitySignals, model: model)
                } else {
                    HistoryUsageSummaryCard(model: model)

                    if trendCardCount(derived) > 0 {
                        CollapsibleSection(
                            title: model.t("Trends"),
                            subtitle: model.t("Local activity, not provider quota"),
                            systemImage: "chart.xyaxis.line",
                            badge: "\(trendCardCount(derived))",
                            initiallyExpanded: true
                        ) {
                            if model.historyUsage.sevenDayBars.contains(where: { $0.tokens > 0 }) {
                                HistorySevenDayTrendCard(bars: model.historyUsage.sevenDayBars, model: model)
                            }
                            if derived.monthlyTrend.contains(where: { $0.tokens > 0 }) {
                                HistoryMonthlyTrendCard(bars: derived.monthlyTrend, model: model)
                            }
                            if derived.requestHistoryTrend.totalRequests > 0 {
                                HistoryRequestTrendCard(trend: derived.requestHistoryTrend, model: model)
                            }
                            if derived.hourlyActivity.buckets.contains(where: { $0.tokens > 0 }) {
                                HistoryHourlyActivityCard(summary: derived.hourlyActivity, model: model)
                            }
                            if !derived.fiveHourBlocks.isEmpty {
                                HistoryFiveHourBlocksCard(blocks: derived.fiveHourBlocks, model: model)
                            }
                            HistoryHeatmapCard(cells: model.historyHeatmapCells, model: model)
                        }
                    }

                    if efficiencyCardCount(derived) > 0 {
                        CollapsibleSection(
                            title: model.t("Efficiency"),
                            systemImage: "bolt.badge.clock",
                            badge: "\(efficiencyCardCount(derived))"
                        ) {
                            if derived.spendForecast.hasForecast {
                                HistorySpendForecastCard(forecast: derived.spendForecast, model: model)
                            }
                            if derived.cacheEfficiency.hasCacheActivity {
                                HistoryCacheEfficiencyCard(efficiency: derived.cacheEfficiency, model: model)
                            }
                            if derived.providerCacheEfficiency.hasAnyActivity {
                                HistoryProviderCacheCard(summary: derived.providerCacheEfficiency, model: model)
                            }
                            if derived.costEfficiency.hasAnyActivity {
                                HistoryCostEfficiencyCard(efficiency: derived.costEfficiency, model: model)
                            }
                            if derived.budgetHistoryTrend.days.contains(where: { $0.hasActivity }) {
                                HistoryBudgetHistoryCard(trend: derived.budgetHistoryTrend, model: model)
                            }
                        }
                    }

                    CollapsibleSection(
                        title: model.t("Breakdown"),
                        systemImage: "list.bullet.rectangle",
                        badge: "\(breakdownCardCount)"
                    ) {
                        if !model.historyUsage.modelBreakdown.isEmpty {
                            HistoryModelBreakdownCard(shares: model.historyUsage.modelBreakdown, model: model)
                        }
                        if !model.historyUsage.projectBreakdown.isEmpty {
                            HistoryProjectBreakdownCard(shares: model.historyUsage.projectBreakdown, model: model)
                        }
                        HistoryUsageTimelineCard(events: model.historyUsage.events, model: model)
                    }
                }

                TokenPilotSectionHeader(
                    title: model.t("Capacity signals"),
                    subtitle: model.t("Provider-reported/manual limit evidence; not token usage analytics."),
                    systemImage: "checkmark.seal"
                ) {
                    SemanticChip(
                        label: "\(capacitySignalCount)",
                        systemImage: "list.bullet",
                        role: .truth
                    )
                }
                .accessibilityAddTraits(.isHeader)

                if model.capacityPresentations.isEmpty && model.limitHistorySamples.isEmpty {
                    HistoryCapacityEmptyState(model: model)
                } else {
                    if !model.capacityPresentations.isEmpty {
                        CurrentCapacitySignalCard(
                            assessments: model.capacityAssessments,
                            presentations: model.capacityPresentations,
                            model: model
                        )
                    }
                    if !model.limitHistorySamples.isEmpty {
                        HistoryLimitSignalCard(samples: model.limitHistorySamples, model: model)
                    }
                }

                if !model.historyUsage.events.isEmpty {
                    HistoryExportCard(model: model)
                }
            }
            .padding(.bottom, TokenPilotDesign.Spacing.sm)
        }
    }

    private var historyProviderFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: TokenPilotDesign.Spacing.xs) {
                historyFilterButton(provider: nil, label: model.t("All"))
                ForEach(model.availableHistoryProviders) { provider in
                    historyFilterButton(
                        provider: provider,
                        label: model.providerDisplayName(provider)
                    )
                }
            }
            .padding(.vertical, 1)
        }
        .accessibilityLabel(model.t("Provider filter"))
    }

    @ViewBuilder
    private func historyFilterButton(provider: Provider?, label: String) -> some View {
        let isSelected = model.selectedHistoryProvider == provider
        CockpitFilterPill(
            title: label,
            accentColor: provider.map { TokenPilotDesign.accent(for: $0) },
            isSelected: isSelected,
            action: { model.selectHistoryProvider(provider) }
        )
    }
}

struct CurrentCapacitySignalCard: View {
    let assessments: [CapacityAssessment]
    let presentations: [CapacityPresentation]
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        let visibleItems = Array(items.prefix(3))

        GlassCard(padding: TokenPilotDesign.cardPaddingCompact, surface: .cardElevated) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Current capacity evidence"), systemImage: "checkmark.seal")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    StatusBadge(label: "\(items.count)", color: TokenPilotDesign.textSecondary)
                }

                if visibleItems.isEmpty {
                    EmptyInlineState(text: model.t("No trusted capacity presentation"))
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(visibleItems.enumerated()), id: \.element.id) { index, item in
                            capacitySignalRow(item)
                            if index < visibleItems.count - 1 {
                                TokenPilotSeparator()
                                    .padding(.vertical, TokenPilotDesign.Spacing.md)
                            }
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.t("Capacity signals"))
        .accessibilityValue(accessibilitySummary)
    }

    private var items: [CapacityDisplayItem] {
        Array(zip(assessments, presentations))
            .map { CapacityDisplayItem(assessment: $0.0, presentation: $0.1, percentDisplay: model.settings.capacityPercentDisplay) }
            .sorted {
                if $0.observedAt != $1.observedAt {
                    return $0.observedAt > $1.observedAt
                }
                return $0.title(language: model.settings.localization.language) < $1.title(language: model.settings.localization.language)
            }
    }

    private var accessibilitySummary: String {
        items.prefix(3)
            .map { accessibilityLabel(for: $0) }
            .joined(separator: "; ")
    }

    private func capacitySignalRow(_ item: CapacityDisplayItem) -> some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
            HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.lg) {
                ProviderSignatureMark(provider: item.provider, size: 24)

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                    Text(item.title(language: model.settings.localization.language))
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)

                    MetricValueText(value: item.primaryValue(language: model.settings.localization.language), figureFont: TokenPilotDesign.Typography.metric.weight(.heavy), wordFont: TokenPilotDesign.Typography.captionStrong)
                        .monospacedDigit()
                        .foregroundStyle(item.progressColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)

                    capacityEvidenceLine(for: item)
                }

                Spacer(minLength: 0)

                capacityStatusCue(for: item)
            }

            if let progressPercent = item.progressPercent {
                CockpitSegmentedBar(
                    percent: progressPercent,
                    color: item.progressColor,
                    height: 6,
                    accessibilityLabel: item.title(language: model.settings.localization.language),
                    accessibilityValue: item.progressAccessibilityValue(language: model.settings.localization.language)
                )
            }

            liveSignalMetadata(for: item)
        }
        .accessibilityElement(children: actionIsButton(item) ? .contain : .combine)
        .accessibilityLabel(accessibilityLabel(for: item))
    }

    @ViewBuilder
    private func liveSignalMetadata(for item: CapacityDisplayItem) -> some View {
        let language = model.settings.localization.language
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
            if let resetAt = item.resetAt, resetAt > Date() {
                HStack(spacing: TokenPilotDesign.Spacing.xs) {
                    Text(model.t("Reset in"))
                    LiveResetCountdown(resetAt: resetAt)
                }
                .font(TokenPilotDesign.Typography.micro)
                .foregroundStyle(TokenPilotDesign.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            }
            let paceText = item.paceText(language: language)
            if !paceText.isEmpty {
                Text(paceText)
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(item.paceZoneColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)
            }
        }
    }

    @ViewBuilder
    private func capacityEvidenceLine(for item: CapacityDisplayItem) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.sm) {
                capacityEvidenceText(for: item)
                actionControl(for: item)
            }

            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                capacityEvidenceText(for: item)
                actionControl(for: item)
            }
        }
    }

    private func capacityEvidenceText(for item: CapacityDisplayItem) -> some View {
        Text(capacityEvidenceDetails(for: item))
            .font(TokenPilotDesign.Typography.caption)
            .foregroundStyle(TokenPilotDesign.textSecondary)
            .lineLimit(2)
            .minimumScaleFactor(0.78)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func capacityEvidenceDetails(for item: CapacityDisplayItem) -> String {
        var details = [
            "\(model.t("Provenance")): \(item.provenanceLabel(language: model.settings.localization.language))",
            "\(model.t("Freshness")): \(item.freshnessLabel(language: model.settings.localization.language))",
            item.resetText(language: model.settings.localization.language)
        ]

        if !actionIsButton(item) {
            details.append("\(model.t("Action")): \(actionTitle(for: item))")
        }

        return details.joined(separator: " · ")
    }

    @ViewBuilder
    private func capacityStatusCue(for item: CapacityDisplayItem) -> some View {
        switch item.assessment.risk {
        case .critical, .warning:
            StatusBadge(
                label: item.statusLabel(language: model.settings.localization.language),
                color: item.statusColor,
                systemImage: capacityStatusIcon(for: item)
            )
        case .normal, .informational, .stale, .unavailable:
            EmptyView()
        }
    }

    private func capacityStatusIcon(for item: CapacityDisplayItem) -> String {
        switch item.assessment.risk {
        case .critical, .warning:
            return "exclamationmark.triangle"
        case .normal, .informational, .stale, .unavailable:
            return "info.circle"
        }
    }

    @ViewBuilder
    private func actionControl(for item: CapacityDisplayItem) -> some View {
        if actionIsButton(item) {
            CockpitActionButton(
                title: actionTitle(for: item),
                systemImage: actionIcon(for: item),
                action: { performAction(for: item) }
            )
            .accessibilityLabel("\(model.t("Action")): \(actionTitle(for: item))")
        }
    }

    private func accessibilityLabel(for item: CapacityDisplayItem) -> String {
        [
            item.title(language: model.settings.localization.language),
            item.primaryValue(language: model.settings.localization.language),
            "\(model.t("Provenance")): \(item.provenanceLabel(language: model.settings.localization.language))",
            "\(model.t("Freshness")): \(item.freshnessLabel(language: model.settings.localization.language))",
            item.resetText(language: model.settings.localization.language),
            item.observedText(language: model.settings.localization.language),
            "\(model.t("Action")): \(actionTitle(for: item))"
        ].joined(separator: ", ")
    }

    private func actionIcon(for item: CapacityDisplayItem) -> String {
        switch item.assessment.actionKey {
        case .waitForReset:
            return "clock"
        case .refreshProvider:
            return "arrow.clockwise"
        case .reviewSource, .openProviderDiagnostics:
            return "wrench.and.screwdriver"
        case .reviewExperimentalConnector:
            return "flask"
        case .enterManualValue:
            return "pencil"
        case .reviewBalance:
            return "creditcard"
        }
    }

    private func actionTitle(for item: CapacityDisplayItem) -> String {
        item.actionLabel(language: model.settings.localization.language)
    }

    private func actionIsButton(_ item: CapacityDisplayItem) -> Bool {
        item.assessment.actionKey != .waitForReset
    }

    private func performAction(for item: CapacityDisplayItem) {
        if item.assessment.actionKey == .refreshProvider {
            Task { await model.refresh() }
        } else {
            model.selectedScreen = .settings
        }
    }
}

struct HistoryLimitSignalCard: View {
    let samples: [ProviderLimitSample]
    @ObservedObject var model: TokenPilotViewModel

    private var sortedSamples: [ProviderLimitSample] {
        samples.sorted { lhs, rhs in
            if lhs.timestamp != rhs.timestamp {
                return lhs.timestamp > rhs.timestamp
            }
            return lhs.id < rhs.id
        }
    }

    private var visibleSamples: [ProviderLimitSample] {
        Array(sortedSamples.prefix(2))
    }

    private var isPreviewingSamples: Bool {
        samples.count > visibleSamples.count
    }

    private var sampleStatusText: String {
        isPreviewingSamples ? "\(visibleSamples.count)/\(samples.count)" : "\(samples.count)"
    }

    private var samplePreviewText: String {
        "\(model.t("Latest limit signals")): \(visibleSamples.count)/\(samples.count)"
    }

    private var samplePreviewSubtitle: String {
        let base = model.t("Historical capacity signals are kept separate from usage event analytics.")
        guard isPreviewingSamples else { return base }
        return "\(samplePreviewText). \(base)"
    }

    private var sampleAccessibilityValue: String {
        guard isPreviewingSamples else {
            return "\(model.t("Capacity signals")) \(samples.count)"
        }
        return "\(samplePreviewText) · \(model.t("Capacity signals")) \(samples.count)"
    }

    var body: some View {
        DisclosureCard(
            padding: 10,
            initiallyExpanded: true,
            accessibilityLabel: model.t("Recorded capacity signal history"),
            accessibilityValue: sampleAccessibilityValue
        ) {
            DisclosureSummaryRow(
                title: model.t("Recorded capacity signal history"),
                subtitle: samplePreviewSubtitle,
                status: sampleStatusText,
                statusColor: TokenPilotDesign.textSecondary,
                systemImage: "waveform.path.ecg.rectangle"
            )
        } content: {
            VStack(spacing: 0) {
                ForEach(Array(visibleSamples.enumerated()), id: \.element.id) { index, sample in
                    HistoryLimitSignalRow(sample: sample, model: model)
                    if index < visibleSamples.count - 1 {
                        TokenPilotSeparator()
                            .padding(.vertical, TokenPilotDesign.Spacing.md)
                    }
                }
            }
        }
    }
}

struct HistoryLimitSignalRow: View {
    let sample: ProviderLimitSample
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
            HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.lg) {
                ProviderSignatureMark(provider: sample.provider, size: 24)

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                    Text(limitTitle)
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)

                    Text(limitEvidenceLine)
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.78)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                VStack(alignment: .trailing, spacing: TokenPilotDesign.Spacing.xs) {
                    MetricValueText(value: shownValue, figureFont: TokenPilotDesign.Typography.metric.weight(.heavy), wordFont: TokenPilotDesign.Typography.captionStrong)
                        .monospacedDigit()
                        .foregroundStyle(TokenPilotDesign.riskColor(sample.usedPercent))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    limitStatusCue
                }
            }

            CockpitSegmentedBar(
                percent: shownPercent,
                color: TokenPilotDesign.riskColor(sample.usedPercent),
                height: 6,
                accessibilityLabel: limitTitle,
                accessibilityValue: progressAccessibilityValue
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var limitTitle: String {
        "\(model.t(sample.provider.displayName)) · \(sample.window.localizedLabel(language: model.settings.localization.language))"
    }

    private var limitEvidenceLine: String {
        [
            "\(model.t("Provenance")): \(sourceLabel)",
            "\(model.t("Confidence")): \(sample.confidence.localizedLabel(language: model.settings.localization.language))",
            "\(model.t("Recorded")): \(TokenPilotFormatters.clock(sample.timestamp, language: model.settings.localization.language))"
        ].joined(separator: " · ")
    }

    /// Follows Settings › Show limits as, like the capacity card above it; this row alone said
    /// "Remaining 23%" while the card said "77% used".
    private var shownPercent: Int {
        model.settings.capacityPercentDisplay.shown(remaining: sample.remainingPercent, used: sample.usedPercent)
    }

    private var shownValue: String {
        let format = model.settings.capacityPercentDisplay == .used ? "%d%% used" : "%d%% left"
        return String(format: model.t(format), shownPercent)
    }

    private var progressAccessibilityValue: String {
        "\(model.t("Remaining")) \(sample.remainingPercent)%, \(model.t("Used")) \(sample.usedPercent)%"
    }

    @ViewBuilder
    private var limitStatusCue: some View {
        if sample.usedPercent >= 70 {
            StatusBadge(
                label: model.t("Risk"),
                color: TokenPilotDesign.riskColor(sample.usedPercent),
                systemImage: "exclamationmark.triangle"
            )
        }
    }

    private var accessibilitySummary: String {
        [
            model.t(sample.provider.displayName),
            sample.window.localizedLabel(language: model.settings.localization.language),
            shownValue,
            sample.usedPercent >= 70 ? model.t("Risk") : nil,
            "\(model.t("Provenance")): \(sourceLabel)",
            sample.confidence.localizedLabel(language: model.settings.localization.language),
            "\(model.t("Recorded")): \(TokenPilotFormatters.clock(sample.timestamp, language: model.settings.localization.language))"
        ].compactMap { $0 }.joined(separator: ", ")
    }

    private var sourceLabel: String {
        model.t(HistorySourceLabelFormatter.localizationKey(for: sample.source))
    }
}

struct HistorySevenDayTrendCard: View {
    let bars: [DailyUsageBar]
    @ObservedObject var model: TokenPilotViewModel
    @State private var hoveredBarID: String?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    private var peakTokens: Int {
        max(bars.map(\.tokens).max() ?? 0, 1)
    }

    private var total: Int {
        bars.reduce(0) { $0 + $1.tokens }
    }

    private var activeDays: Int {
        bars.filter { $0.tokens > 0 }.count
    }

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Last 7 days"), systemImage: "chart.bar")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    SemanticChip(
                        label: TokenPilotFormatters.compactNumber(total),
                        systemImage: "number",
                        role: .neutral
                    )
                }

                ZStack(alignment: .bottom) {
                    GeometryReader { geo in
                        Path { path in
                            let midY = geo.size.height * 0.42
                            path.move(to: CGPoint(x: 0, y: midY))
                            path.addLine(to: CGPoint(x: geo.size.width, y: midY))
                        }
                        .stroke(palette.separatorColor.opacity(0.65), style: StrokeStyle(lineWidth: 0.6, dash: [3, 3]))
                    }
                    .frame(height: 56)
                    .allowsHitTesting(false)

                    HStack(alignment: .bottom, spacing: TokenPilotDesign.Spacing.sm) {
                        ForEach(bars) { bar in
                            HistoryTrendBar(
                                bar: bar,
                                peakTokens: peakTokens,
                                isPeak: bar.tokens == peakTokens && bar.tokens > 0,
                                isHovered: hoveredBarID == bar.id
                            )
                            .onHover { hovering in
                                hoveredBarID = hovering ? bar.id : (hoveredBarID == bar.id ? nil : hoveredBarID)
                            }
                        }
                    }
                    .frame(height: 56)
                }
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            colorScheme == .dark
                                ? Color.black.opacity(0.22)
                                : Color(red: 0.08, green: 0.14, blue: 0.28).opacity(0.03)
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(palette.borderColor().opacity(0.6), lineWidth: 0.75)
                )

                Text(summaryText)
                    .font(TokenPilotDesign.Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(hoveredBar == nil ? palette.text(.secondary) : palette.text(.primary))
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var hoveredBar: DailyUsageBar? {
        guard let hoveredBarID else { return nil }
        return bars.first { $0.id == hoveredBarID }
    }

    private var summaryText: String {
        if let bar = hoveredBar {
            let day = LocalizedDateLabels.weekday(englishAbbreviation: bar.dayLabel, language: model.settings.localization.language)
            return "\(day) · \(TokenPilotFormatters.compactNumber(bar.tokens)) \(model.t("tok"))"
        }
        return "\(activeDays)/\(bars.count) \(model.t("active days"))"
    }

    private var accessibilitySummary: String {
        let detail = bars
            .map { "\($0.dayLabel) \(TokenPilotFormatters.compactNumber($0.tokens))" }
            .joined(separator: ", ")
        return "\(model.t("Last 7 days")), \(TokenPilotFormatters.compactNumber(total)), \(detail)"
    }
}

private struct HistoryTrendBar: View {
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.tokenPilotSemanticPalette) private var palette
    let bar: DailyUsageBar
    let peakTokens: Int
    let isPeak: Bool
    var isHovered: Bool = false

    private var fillRatio: Double {
        // Keep a visible floor so an active-but-tiny day is never mistaken for an idle day.
        guard bar.tokens > 0 else { return 0 }
        return max(Double(bar.tokens) / Double(peakTokens), 0.08)
    }

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { geometry in
                VStack(spacing: 2) {
                    Spacer(minLength: 0)
                    if isPeak || isHovered {
                        Circle()
                            .fill(barTopColor)
                            .frame(width: 4, height: 4)
                    }
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [barTopColor, barBottomColor],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(height: max(geometry.size.height * fillRatio, bar.tokens > 0 ? 4 : 1.5))
                        .shadow(color: barTopColor.opacity((isPeak || isHovered) ? 0.35 : 0), radius: 5)
                }
                .frame(maxWidth: .infinity)
            }

            Rectangle()
                .fill(palette.separatorColor)
                .frame(height: 0.5)
                .padding(.top, 2)

            Text(LocalizedDateLabels.weekday(englishAbbreviation: bar.dayLabel, language: language))
                .font(TokenPilotDesign.Typography.micro)
                .foregroundStyle(isHovered ? palette.text(.primary) : palette.text(.secondary))
                .lineLimit(1)
                .padding(.top, TokenPilotDesign.Spacing.xxs)
        }
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.xs, style: .continuous)
                .fill(isHovered ? palette.surface(.chip).opacity(0.55) : Color.clear)
        )
        .contentShape(Rectangle())
    }

    private var barTopColor: Color {
        if isHovered { return palette.status(.calm) }
        return isPeak ? palette.status(.calm) : palette.status(.goal).opacity(0.75)
    }

    private var barBottomColor: Color {
        if isHovered { return palette.status(.calm).opacity(0.55) }
        return isPeak ? palette.status(.calm).opacity(0.52) : palette.status(.trust).opacity(0.32)
    }
}

struct HistoryHeatmapCard: View {
    let cells: [UsageHeatCell]
    @ObservedObject var model: TokenPilotViewModel
    @State private var hoveredCell: UsageHeatCell?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    private var grid: [[UsageHeatCell]] {
        guard !cells.isEmpty else { return [] }
        let calendar = Calendar.current
        // Group by ISO week so columns are Mon..Sun like GitHub's contribution graph.
        let grouped = Dictionary(grouping: cells) { cell -> Date in
            let date = Self.dateFormatter.date(from: cell.dateKey) ?? Date()
            return calendar.date(from: calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)) ?? date
        }
        let byKey = Dictionary(cells.map { ($0.dateKey, $0) }, uniquingKeysWith: { first, _ in first })
        let weeks = grouped.keys.sorted()
        return weeks.map { week in
            (0..<7).compactMap { dayOffset in
                guard let date = calendar.date(byAdding: .day, value: dayOffset, to: week) else { return nil }
                return byKey[Self.dateFormatter.string(from: date)]
            }
        }
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private var totalTokens: Int {
        cells.reduce(0) { $0 + $1.tokens }
    }

    var body: some View {
        let weeks = grid
        return GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Activity heatmap"), systemImage: "square.grid.3x3.fill")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    CockpitPeriodSwitcher(
                        selection: $model.heatmapWeeks,
                        spacing: 2,
                        padding: 2
                    ) { current, select in
                        ForEach([4, 8, 12], id: \.self) { weekCount in
                            CockpitPeriodButton(
                                title: String(format: model.t("%dw"), weekCount),
                                isSelected: current == weekCount,
                                height: 22,
                                compact: true,
                                action: { select(weekCount) }
                            )
                        }
                    }
                    .frame(width: 126)
                    .accessibilityLabel(model.t("Heatmap range"))
                }

                if weeks.isEmpty {
                    EmptyInlineState(text: model.t("Local activity, not provider quota"))
                } else {
                    HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.xxs) {
                        ForEach(weeks.indices, id: \.self) { column in
                            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xxs) {
                                monthLabel(column: column, weeks: weeks)
                                    .fixedSize()
                                    .frame(maxWidth: .infinity, minHeight: 10, maxHeight: 10, alignment: .leading)
                                ForEach(0..<7, id: \.self) { row in
                                    heatCell(safeCell(weeks, column: column, row: row))
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(
                                colorScheme == .dark
                                    ? Color.black.opacity(0.22)
                                    : Color(red: 0.08, green: 0.14, blue: 0.28).opacity(0.03)
                            )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(palette.borderColor().opacity(0.6), lineWidth: 0.75)
                    )

                    HStack(spacing: TokenPilotDesign.Spacing.md) {
                        Text(heatmapSummaryText)
                            .font(TokenPilotDesign.Typography.caption)
                            .monospacedDigit()
                            .foregroundStyle(hoveredCell == nil ? palette.text(.tertiary) : palette.text(.primary))
                            .lineLimit(1)

                        Spacer(minLength: 0)

                        HStack(spacing: 3) {
                            ForEach(0..<5, id: \.self) { level in
                                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                    .fill(heatColor(level: level))
                                    .frame(width: 7, height: 7)
                            }
                        }
                        .accessibilityHidden(true)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var heatmapSummaryText: String {
        if let cell = hoveredCell {
            return "\(cell.dateKey) · \(TokenPilotFormatters.compactNumber(cell.tokens)) \(model.t("tok"))"
        }
        return "\(TokenPilotFormatters.compactNumber(totalTokens)) \(model.t("tok"))"
    }

    private func safeCell(_ weeks: [[UsageHeatCell]], column: Int, row: Int) -> UsageHeatCell? {
        guard column >= 0, column < weeks.count else { return nil }
        let week = weeks[column]
        guard row >= 0, row < week.count else { return nil }
        return week[row]
    }

    @ViewBuilder
    private func monthLabel(column: Int, weeks: [[UsageHeatCell]]) -> some View {
        let month = monthOfWeek(column: column, weeks: weeks)
        if month == nil {
            Color.clear
        } else {
            Text(month ?? "")
                .font(TokenPilotDesign.Typography.axis)
                .foregroundStyle(palette.text(.tertiary))
                .lineLimit(1)
        }
    }

    private func monthOfWeek(column: Int, weeks: [[UsageHeatCell]]) -> String? {
        guard column >= 0, column < weeks.count else { return nil }
        guard let firstCell = weeks[column].first else { return nil }
        guard let date = Self.dateFormatter.date(from: firstCell.dateKey) else { return nil }
        let language = model.settings.localization.language
        let previousMonth: String?
        if column > 0, column - 1 < weeks.count, let prevCell = weeks[column - 1].first,
           let prevDate = Self.dateFormatter.date(from: prevCell.dateKey) {
            previousMonth = LocalizedDateLabels.monthAbbreviation(for: prevDate, language: language)
        } else {
            previousMonth = nil
        }
        let month = LocalizedDateLabels.monthAbbreviation(for: date, language: language)
        return month == previousMonth ? nil : month
    }

    @ViewBuilder
    private func heatCell(_ cell: UsageHeatCell?) -> some View {
        if let cell {
            let isHovered = hoveredCell?.dateKey == cell.dateKey
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(heatColor(level: cell.level))
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(palette.text(.primary).opacity(isHovered ? 1.0 : 0), lineWidth: 1.2)
                )
                .scaleEffect(isHovered ? 1.08 : 1.0)
                .aspectRatio(1, contentMode: .fit)
                .onHover { hovering in
                    hoveredCell = hovering ? cell : (hoveredCell?.dateKey == cell.dateKey ? nil : hoveredCell)
                }
                .help("\(cell.dateKey): \(TokenPilotFormatters.compactNumber(cell.tokens)) tok")
        } else {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(palette.surface(.separator).opacity(0.4))
                .aspectRatio(1, contentMode: .fit)
        }
    }

    private func heatColor(level: Int) -> Color {
        switch level {
        case 0: return palette.surface(.separator).opacity(0.5)
        case 1: return palette.status(.trust).opacity(0.30)
        case 2: return palette.status(.trust).opacity(0.50)
        case 3: return palette.status(.trust).opacity(0.72)
        default: return palette.status(.calm).opacity(0.85)
        }
    }

    private var accessibilitySummary: String {
        "\(model.t("Activity heatmap")), \(model.heatmapWeeks)w, \(TokenPilotFormatters.compactNumber(totalTokens)) tok"
    }
}

struct HistoryProjectBreakdownCard: View {
    let shares: [ProjectUsageShare]
    @ObservedObject var model: TokenPilotViewModel

    @State private var showingAllProjects = false
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride
    @Environment(\.tokenPilotSemanticPalette) private var palette

    private var reduceMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }

    private var visibleShares: [ProjectUsageShare] {
        showingAllProjects ? Array(shares.prefix(12)) : Array(shares.prefix(4))
    }

    private var hasMore: Bool { shares.count > 4 }

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Projects"), systemImage: "folder")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    SemanticChip(
                        label: "\(shares.count)",
                        systemImage: "list.number",
                        role: .neutral
                    )
                }

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                    ForEach(visibleShares) { share in
                        HistoryProjectRow(share: share, model: model)
                    }
                }

                if hasMore {
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) { showingAllProjects.toggle() }
                    } label: {
                        Text(showingAllProjects ? model.t("Show fewer projects") : model.t("Show all projects"))
                            .padding(.vertical, TokenPilotDesign.Spacing.sm)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(palette.status(.calm))
                    .focusable()
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.t("Projects"))
    }
}

private struct HistoryProjectRow: View {
    let share: ProjectUsageShare
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        let accent = palette.accent(for: share.provider)
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.sm) {
                Circle()
                    .fill(accent)
                    .frame(width: 7, height: 7)

                Text(share.label)
                    .font(TokenPilotDesign.Typography.label)
                    .foregroundStyle(palette.text(.primary))
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: TokenPilotDesign.Spacing.sm)

                Text(TokenPilotFormatters.compactNumber(share.tokens))
                    .font(TokenPilotDesign.Typography.metric)
                    .monospacedDigit()
                    .foregroundStyle(palette.text(.primary))
            }

            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                CockpitSegmentedBar(
                    percent: share.tokenPercent,
                    color: accent,
                    height: 5,
                    showThresholdTicks: false,
                    accessibilityLabel: share.label,
                    accessibilityValue: "\(share.tokenPercent)%"
                )

                Text("\(share.tokenPercent)%")
                    .font(TokenPilotDesign.Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(palette.text(.secondary))
                    .frame(width: 34, alignment: .trailing)
            }

            Text(detailText)
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(palette.text(.secondary))
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(share.label), \(share.tokenPercent)%, \(detailText)")
    }

    private var detailText: String {
        var parts = [
            model.providerDisplayName(share.provider),
            "\(share.requestCount) \(model.t("Requests"))"
        ]
        if let cost = share.estimatedCostUSD, cost > 0 {
            parts.append("\(model.formattedCost(cost)) \(model.t("est."))")
        }
        return parts.joined(separator: " · ")
    }
}

struct HistoryUsageTimelineCard: View {
    let events: [UsageEvent]
    @ObservedObject var model: TokenPilotViewModel

    private var visibleEvents: [UsageEvent] {
        Array(events.sorted { $0.timestamp > $1.timestamp }.prefix(4))
    }

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Recent usage"), systemImage: "clock.arrow.circlepath")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    StatusBadge(label: "\(events.count)", color: TokenPilotDesign.textSecondary)
                }

                VStack(spacing: 0) {
                    ForEach(Array(visibleEvents.enumerated()), id: \.element.id) { index, event in
                        HistoryUsageEventRow(event: event, model: model)
                        if index < visibleEvents.count - 1 {
                            TokenPilotSeparator()
                                .padding(.vertical, TokenPilotDesign.Spacing.md)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.t("Usage events"))
    }
}

struct HistoryUsageEventRow: View {
    let event: UsageEvent
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
            HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.lg) {
                ProviderSignatureMark(provider: event.provider, size: 22)

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                    Text(eventTitle)
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)

                    Text(eventEvidenceLine)
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.78)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                VStack(alignment: .trailing, spacing: TokenPilotDesign.Spacing.xxs) {
                    Text(TokenPilotFormatters.compactNumber(event.totalTokens))
                        .font(TokenPilotDesign.Typography.metric)
                        .monospacedDigit()
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    Text(model.t("Total"))
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                        .lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var eventTitle: String {
        if let modelName = event.model, !modelName.isEmpty {
            return "\(model.t(event.provider.displayName)) · \(modelName)"
        }
        return model.t(event.provider.displayName)
    }

    private var eventDetail: String {
        [
            "\(model.t("Input")) \(TokenPilotFormatters.compactNumber(event.inputTokens))",
            "\(model.t("Output")) \(TokenPilotFormatters.compactNumber(event.outputTokens))",
            "\(model.t("Requests")) \(event.requestCount)"
        ].joined(separator: " · ")
    }

    private var eventEvidenceLine: String {
        [
            eventDetail,
            "\(model.t("Provenance")): \(sourceLabel)",
            "\(model.t("Recorded")): \(TokenPilotFormatters.clock(event.timestamp, language: model.settings.localization.language))",
            qualifierText
        ].joined(separator: " · ")
    }

    private var qualifierText: String {
        if event.isExperimental {
            return model.t("Experimental")
        }
        if event.isEstimated {
            return model.t("Estimated")
        }
        return model.t("Usage events only")
    }

    private var accessibilitySummary: String {
        [
            eventTitle,
            "\(model.t("Total")) \(TokenPilotFormatters.compactNumber(event.totalTokens))",
            eventDetail,
            "\(model.t("Provenance")): \(sourceLabel)",
            "\(model.t("Recorded")): \(TokenPilotFormatters.clock(event.timestamp, language: model.settings.localization.language))",
            qualifierText
        ].joined(separator: ", ")
    }

    private var sourceLabel: String {
        model.t(HistorySourceLabelFormatter.localizationKey(for: event.dataSource))
    }
}

struct HistoryExportCard: View {
    @ObservedObject var model: TokenPilotViewModel
    @State private var showingSharePreview = false
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact, surface: .cardMuted) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.sm) {
                    Label(model.t("Export"), systemImage: "square.and.arrow.down")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    CockpitPeriodSwitcher(
                        selection: $model.exportFormat,
                        spacing: 2,
                        padding: 2
                    ) { current, select in
                        ForEach(UsageExportFormat.allCases) { format in
                            CockpitPeriodButton(
                                title: format.rawValue.uppercased(),
                                isSelected: current == format,
                                height: 24,
                                compact: true,
                                action: { select(format) }
                            )
                        }
                    }
                    .frame(width: 108)
                    .accessibilityLabel(model.t("Format"))

                    CockpitActionButton(
                        title: model.t("Export…"),
                        tint: palette.status(.goal),
                        isProminent: true,
                        action: { model.exportHistory() }
                    )
                }

                Text(privacyCopy)
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(palette.text(.secondary))
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: TokenPilotDesign.Spacing.sm) {
                    CockpitActionButton(
                        title: model.t("Preview & Save"),
                        systemImage: "macwindow",
                        action: { showingSharePreview = true }
                    )

                    Spacer(minLength: 0)

                    CockpitActionButton(
                        title: model.t("Copy Share Card"),
                        systemImage: "photo.on.rectangle.angled",
                        action: { model.copyUsageShareCardToPasteboard() }
                    )
                }
            }
        }
        .accessibilityElement(children: .contain)
        .sheet(isPresented: $showingSharePreview) {
            ShareCardPreviewSheet(model: model, isPresented: $showingSharePreview)
        }
    }

    private var privacyCopy: String {
        model.t("Exports selected usage events and provider summaries only. Credentials, secret tokens, chat IDs, webhooks, local file paths, prompts, and responses are not included.")
    }
}

struct ShareCardPreviewSheet: View {
    @ObservedObject var model: TokenPilotViewModel
    @Binding var isPresented: Bool
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
            HStack {
                Text(model.t("Share Card Preview"))
                    .font(TokenPilotDesign.Typography.cardTitle)
                    .foregroundStyle(palette.text(.primary))

                Spacer(minLength: 8)

                CockpitPeriodSwitcher(
                    selection: $model.shareCardTheme,
                    spacing: 2,
                    padding: 2
                ) { current, select in
                    ForEach(ShareCardTheme.allCases) { theme in
                        CockpitPeriodButton(
                            title: model.t(theme.labelKey),
                            isSelected: current == theme,
                            height: 24,
                            compact: true,
                            action: { select(theme) }
                        )
                    }
                }
                .frame(width: 192)
                .accessibilityLabel(model.t("Share Card Preview"))
            }

            UsageShareCardView(
                data: model.makeUsageShareCardData(),
                language: model.settings.localization.language,
                theme: model.shareCardTheme,
                currency: model.settings.displayCurrency
            )
            .scaleEffect(0.78, anchor: .center)
            .frame(width: 440, height: 245)

            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                CockpitActionButton(
                    title: model.t("Save PNG…"),
                    systemImage: "square.and.arrow.down",
                    action: { model.saveUsageShareCardPNG(theme: model.shareCardTheme) }
                )

                CockpitActionButton(
                    title: model.t("Copy Share Card"),
                    systemImage: "photo.on.rectangle.angled",
                    tint: palette.status(.goal),
                    isProminent: true,
                    action: {
                        model.copyUsageShareCardToPasteboard(theme: model.shareCardTheme)
                        isPresented = false
                    }
                )

                Spacer(minLength: 0)

                CockpitActionButton(
                    title: model.t("Done"),
                    action: { isPresented = false }
                )
            }
        }
        .padding(TokenPilotDesign.Spacing.xl)
        .frame(width: 484)
    }
}

struct HistoryCapacityEmptyState: View {
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        EmptyStateCard(
            icon: "checkmark.seal",
            title: model.t("No capacity signals yet"),
            message: model.t("Run Auto-detect or Provider Diagnostics to recover source health."),
            actionLabel: model.t("Open Provider Diagnostics"),
            action: { model.openProviderDiagnostics() }
        )
    }
}

struct HistoryEmptyState: View {
    let hasLimitSignals: Bool
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        EmptyStateCard(
            icon: hasLimitSignals ? "doc.text.magnifyingglass" : "tray",
            title: model.t("No usage events recorded"),
            message: model.t(hasLimitSignals ? "Capacity signals are available above, but no token usage events are stored for this period." : "Token totals come only from stored usage events."),
            actionLabel: model.t("Open Provider Diagnostics"),
            action: { model.openProviderDiagnostics() }
        )
    }
}
