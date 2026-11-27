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

                Picker(
                    model.t("Period"),
                    selection: Binding(
                        get: { model.selectedHistoryPeriod },
                        set: { model.selectHistoryPeriod($0) }
                    )
                ) {
                    ForEach(HistoryPeriod.allCases) { period in
                        Text(model.t(period.label)).tag(period)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(height: 28)
                .accessibilityLabel(model.t("Period"))
                .focusable()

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
        if isSelected {
            Button(label) {
                model.selectHistoryProvider(provider)
            }
            .tokenPilotProminentGlassButton(tint: TokenPilotDesign.trust)
            .controlSize(.small)
        } else {
            Button(label) {
                model.selectHistoryProvider(provider)
            }
            .tokenPilotGlassButton()
            .controlSize(.small)
        }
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
                ProgressLine(
                    percent: progressPercent,
                    color: item.progressColor,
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
            Button {
                performAction(for: item)
            } label: {
                Label {
                    Text(actionTitle(for: item))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                } icon: {
                    Image(systemName: actionIcon(for: item))
                }
                .font(TokenPilotDesign.Typography.micro)
            }
            .tokenPilotGlassButton()
            .controlSize(.small)
            .accessibilityLabel("\(model.t("Action")): \(actionTitle(for: item))")
            .focusable()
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

            ProgressLine(
                percent: shownPercent,
                color: TokenPilotDesign.riskColor(sample.usedPercent),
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
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Last 7 days"), systemImage: "chart.bar")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    SemanticChip(
                        label: TokenPilotFormatters.compactNumber(total),
                        systemImage: "number",
                        role: .neutral
                    )
                }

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
                .frame(height: 38)

                Text(summaryText)
                    .font(TokenPilotDesign.Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(hoveredBar == nil ? TokenPilotDesign.textSecondary : TokenPilotDesign.textPrimary)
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
    let bar: DailyUsageBar
    let peakTokens: Int
    let isPeak: Bool
    var isHovered: Bool = false

    private var fillRatio: Double {
        // Keep a visible floor so an active-but-tiny day is never mistaken for an idle day.
        guard bar.tokens > 0 else { return 0 }
        return max(Double(bar.tokens) / Double(peakTokens), 0.06)
    }

    var body: some View {
        VStack(spacing: TokenPilotDesign.Spacing.xxs) {
            GeometryReader { geometry in
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.xxs, style: .continuous)
                        .fill(barFill)
                        .frame(height: max(geometry.size.height * fillRatio, bar.tokens > 0 ? 2 : 1))
                }
                .frame(maxWidth: .infinity)
            }

            Text(LocalizedDateLabels.weekday(englishAbbreviation: bar.dayLabel, language: language))
                .font(TokenPilotDesign.Typography.micro)
                .foregroundStyle(isHovered ? TokenPilotDesign.textPrimary : TokenPilotDesign.textSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    private var barFill: Color {
        if isHovered {
            return TokenPilotDesign.calm
        }
        return isPeak ? TokenPilotDesign.calm : TokenPilotDesign.trust.opacity(0.55)
    }
}

struct HistoryRequestTrendCard: View {
    let trend: RequestHistoryTrend
    @ObservedObject var model: TokenPilotViewModel

    private var peakCount: Int {
        max(trend.days.map(\.requestCount).max() ?? 0, 1)
    }

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Requests trend"), systemImage: "bolt.badge.clock")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Text(TokenPilotFormatters.compactNumber(trend.totalRequests))
                        .font(TokenPilotDesign.Typography.metricCompact)
                        .monospacedDigit()
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                        .lineLimit(1)
                }

                HStack(alignment: .bottom, spacing: TokenPilotDesign.Spacing.sm) {
                    ForEach(trend.days) { bar in
                        VStack(spacing: TokenPilotDesign.Spacing.xxs) {
                            GeometryReader { geometry in
                                VStack(spacing: 0) {
                                    Spacer(minLength: 0)
                                    RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.xxs, style: .continuous)
                                        .fill(bar.requestCount == peakCount && bar.requestCount > 0 ? TokenPilotDesign.calm : TokenPilotDesign.trust.opacity(0.55))
                                        .frame(height: max(geometry.size.height * fillRatio(bar), bar.requestCount > 0 ? 2 : 1))
                                }
                                .frame(maxWidth: .infinity)
                            }

                            Text(LocalizedDateLabels.weekday(englishAbbreviation: bar.dayLabel, language: model.settings.localization.language))
                                .font(TokenPilotDesign.Typography.micro)
                                .foregroundStyle(TokenPilotDesign.textSecondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 38)

                if !summaryText.isEmpty {
                    Text(summaryText)
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                        .lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(model.t("Requests trend")), \(TokenPilotFormatters.compactNumber(trend.totalRequests))")
    }

    private func fillRatio(_ bar: DailyRequestBar) -> Double {
        guard bar.requestCount > 0 else { return 0 }
        return max(Double(bar.requestCount) / Double(peakCount), 0.06)
    }

    private var summaryText: String {
        guard let peak = trend.peakDayLabel else { return "" }
        return "\(model.t("Peak")): \(LocalizedDateLabels.weekday(englishAbbreviation: peak, language: model.settings.localization.language))"
    }
}

struct HistoryMonthlyTrendCard: View {
    let bars: [MonthlyUsageBar]
    @ObservedObject var model: TokenPilotViewModel
    @State private var hoveredMonthLabel: String?

    private var peakTokens: Int {
        max(bars.map(\.tokens).max() ?? 0, 1)
    }

    private var total: Int {
        bars.reduce(0) { $0 + $1.tokens }
    }

    private var activeMonths: Int {
        bars.filter { $0.tokens > 0 }.count
    }

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Monthly trend"), systemImage: "chart.bar.xaxis")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    SemanticChip(
                        label: TokenPilotFormatters.compactNumber(total),
                        systemImage: "number",
                        role: .neutral
                    )
                }

                // Twelve bars share the card's width. In a horizontal scroll view each sized itself to
                // its label ("10월 '25"), nine fitted, and the rest ran off the card with no visible
                // way to scroll to them.
                HStack(alignment: .bottom, spacing: TokenPilotDesign.Spacing.xs) {
                    ForEach(bars) { bar in
                        HistoryMonthlyBar(
                            bar: bar,
                            peakTokens: peakTokens,
                            isPeak: bar.tokens == peakTokens && bar.tokens > 0,
                            isHovered: hoveredMonthLabel == bar.monthLabel,
                            model: model
                        )
                        .onHover { hovering in
                            hoveredMonthLabel = hovering ? bar.monthLabel : (hoveredMonthLabel == bar.monthLabel ? nil : hoveredMonthLabel)
                        }
                    }
                }
                .frame(height: 38)

                Text(summaryText)
                    .font(TokenPilotDesign.Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(hoveredBar == nil ? TokenPilotDesign.textSecondary : TokenPilotDesign.textPrimary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var hoveredBar: MonthlyUsageBar? {
        guard let hoveredMonthLabel else { return nil }
        return bars.first { $0.monthLabel == hoveredMonthLabel }
    }

    private var summaryText: String {
        if let bar = hoveredBar {
            return "\(bar.monthLabel) · \(TokenPilotFormatters.compactNumber(bar.tokens)) \(model.t("tok"))"
        }
        return "\(activeMonths)/\(bars.count) \(model.t("active months"))"
    }

    private var accessibilitySummary: String {
        let detail = bars
            .map { "\($0.monthLabel) \(TokenPilotFormatters.compactNumber($0.tokens))" }
            .joined(separator: ", ")
        return "\(model.t("Monthly trend")), \(TokenPilotFormatters.compactNumber(total)), \(detail)"
    }
}

private struct HistoryMonthlyBar: View {
    let bar: MonthlyUsageBar
    let peakTokens: Int
    let isPeak: Bool
    var isHovered: Bool = false
    /// The year is spelled only at January, where it changes; on the first bar it did not fit.
    var showsYear = false
    @ObservedObject var model: TokenPilotViewModel

    private var fillRatio: Double {
        guard bar.tokens > 0 else { return 0 }
        return max(Double(bar.tokens) / Double(peakTokens), 0.06)
    }

    var body: some View {
        VStack(spacing: TokenPilotDesign.Spacing.xxs) {
            GeometryReader { geometry in
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.xxs, style: .continuous)
                        .fill((isHovered || isPeak) ? TokenPilotDesign.calm : TokenPilotDesign.trust.opacity(0.55))
                        .frame(height: max(geometry.size.height * fillRatio, bar.tokens > 0 ? 2 : 1))
                }
                .frame(maxWidth: .infinity)
            }

            Text(monthLabelText)
                .font(TokenPilotDesign.Typography.micro)
                .foregroundStyle(isHovered ? TokenPilotDesign.textPrimary : TokenPilotDesign.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(bar.monthLabel), \(TokenPilotFormatters.compactNumber(bar.tokens)) \(model.t("tok"))")
    }

    private var monthLabelText: String {
        let parts = bar.monthLabel.split(separator: "-")
        guard parts.count == 2, let year = parts.first, let month = parts.last else { return bar.monthLabel }
        let shortMonth = monthName(Int(month))
        return showsYear || Int(month) == 1 ? "\(shortMonth) '\(year.suffix(2))" : shortMonth
    }

    private func monthName(_ month: Int?) -> String {
        LocalizedDateLabels.monthAbbreviation(monthNumber: month, language: model.settings.localization.language)
    }
}

struct HistoryHeatmapCard: View {
    let cells: [UsageHeatCell]
    @ObservedObject var model: TokenPilotViewModel
    @State private var hoveredCell: UsageHeatCell?

    private var grid: [[UsageHeatCell]] {
        guard !cells.isEmpty else { return [] }
        let calendar = Calendar.current
        // Group by ISO week so columns are Mon..Sun like GitHub's contribution graph.
        // One shared formatter and one keyed lookup. This built a DateFormatter per cell and, for
        // each of the 84 slots, flattened every group and scanned it — on every body pass.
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
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Activity heatmap"), systemImage: "square.grid.3x3.fill")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Picker(model.t("Heatmap range"), selection: $model.heatmapWeeks) {
                        Text(String(format: model.t("%dw"), 4)).tag(4)
                        Text(String(format: model.t("%dw"), 8)).tag(8)
                        Text(String(format: model.t("%dw"), 12)).tag(12)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 150)
                }

                if weeks.isEmpty {
                    EmptyInlineState(text: model.t("Local activity, not provider quota"))
                } else {
                    // Columns share the card's width, cells square up to 20 pt. Fixed 9 pt cells in a
                    // scroll view left 60% of the card empty, and each month label, squeezed into
                    // its 9 pt column, showed only "…". A label now runs on over the columns after
                    // it, which are blank until the next month starts.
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
                            .frame(maxWidth: 20)
                        }
                    }

                    Text(heatmapSummaryText)
                        .font(TokenPilotDesign.Typography.caption)
                        .monospacedDigit()
                        .foregroundStyle(hoveredCell == nil ? TokenPilotDesign.textTertiary : TokenPilotDesign.textPrimary)
                        .lineLimit(1)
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
                .foregroundStyle(TokenPilotDesign.textTertiary)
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
            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.xxs, style: .continuous)
                .fill(heatColor(level: cell.level))
                .overlay(
                    RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.xxs, style: .continuous)
                        .stroke(TokenPilotDesign.textPrimary.opacity(isHovered ? 0.85 : 0), lineWidth: 1)
                )
                .aspectRatio(1, contentMode: .fit)
                .onHover { hovering in
                    hoveredCell = hovering ? cell : (hoveredCell?.dateKey == cell.dateKey ? nil : hoveredCell)
                }
                .help("\(cell.dateKey): \(TokenPilotFormatters.compactNumber(cell.tokens)) tok")
        } else {
            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.xxs, style: .continuous)
                .fill(TokenPilotDesign.surface(.separator).opacity(0.4))
                .aspectRatio(1, contentMode: .fit)
        }
    }

    private func heatColor(level: Int) -> Color {
        switch level {
        case 0: return TokenPilotDesign.surface(.separator).opacity(0.5)
        case 1: return TokenPilotDesign.trust.opacity(0.30)
        case 2: return TokenPilotDesign.trust.opacity(0.50)
        case 3: return TokenPilotDesign.trust.opacity(0.72)
        default: return TokenPilotDesign.calm.opacity(0.85)
        }
    }

    private var accessibilitySummary: String {
        "\(model.t("Activity heatmap")), \(model.heatmapWeeks)w, \(TokenPilotFormatters.compactNumber(totalTokens)) tok"
    }
}

    struct HistoryModelBreakdownCard: View {
        let shares: [ModelUsageShare]
        @ObservedObject var model: TokenPilotViewModel

        @State private var showingAllModels = false
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride

    private var reduceMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }

        private var visibleShares: [ModelUsageShare] {
            showingAllModels ? Array(shares.prefix(12)) : Array(shares.prefix(4))
        }

        private var hasMore: Bool { shares.count > 4 }

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Models"), systemImage: "cpu")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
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
                        HistoryModelRow(share: share, model: model)
                    }
                }

                if hasMore {
                    // A text-only 11pt strip that the keyboard never reached and that animated under
                    // Reduce Motion: the rows past the fifth were unreachable without a trackpad.
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) { showingAllModels.toggle() }
                    } label: {
                        Text(showingAllModels ? model.t("Show fewer models") : model.t("Show all models"))
                            .padding(.vertical, TokenPilotDesign.Spacing.sm)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.calm)
                    .focusable()
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.t("Models"))
    }
}

private struct HistoryModelRow: View {
    let share: ModelUsageShare
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.sm) {
                Circle()
                    .fill(TokenPilotDesign.accent(for: share.provider))
                    .frame(width: 7, height: 7)

                Text(share.model)
                    .font(TokenPilotDesign.Typography.label)
                    .foregroundStyle(TokenPilotDesign.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: TokenPilotDesign.Spacing.sm)

                Text(TokenPilotFormatters.compactNumber(share.tokens))
                    .font(TokenPilotDesign.Typography.metric)
                    .monospacedDigit()
                    .foregroundStyle(TokenPilotDesign.textPrimary)
            }

            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                ProgressView(value: Double(share.tokenPercent), total: 100)
                    .progressViewStyle(.linear)
                    .tint(TokenPilotDesign.accent(for: share.provider))
                    .frame(height: 3)

                Text("\(share.tokenPercent)%")
                    .font(TokenPilotDesign.Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .frame(width: 34, alignment: .trailing)
            }

            Text(detailText)
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(share.model), \(share.tokenPercent)%, \(detailText)")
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

struct HistoryProjectBreakdownCard: View {
    let shares: [ProjectUsageShare]
    @ObservedObject var model: TokenPilotViewModel

    @State private var showingAllProjects = false
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride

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
                        .foregroundStyle(TokenPilotDesign.textPrimary)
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
                    // A text-only 11pt strip that the keyboard never reached and that animated under
                    // Reduce Motion: the rows past the fifth were unreachable without a trackpad.
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) { showingAllProjects.toggle() }
                    } label: {
                        Text(showingAllProjects ? model.t("Show fewer projects") : model.t("Show all projects"))
                            .padding(.vertical, TokenPilotDesign.Spacing.sm)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.calm)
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

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.sm) {
                Circle()
                    .fill(TokenPilotDesign.accent(for: share.provider))
                    .frame(width: 7, height: 7)

                Text(share.label)
                    .font(TokenPilotDesign.Typography.label)
                    .foregroundStyle(TokenPilotDesign.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: TokenPilotDesign.Spacing.sm)

                Text(TokenPilotFormatters.compactNumber(share.tokens))
                    .font(TokenPilotDesign.Typography.metric)
                    .monospacedDigit()
                    .foregroundStyle(TokenPilotDesign.textPrimary)
            }

            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                ProgressView(value: Double(share.tokenPercent), total: 100)
                    .progressViewStyle(.linear)
                    .tint(TokenPilotDesign.accent(for: share.provider))
                    .frame(height: 3)

                Text("\(share.tokenPercent)%")
                    .font(TokenPilotDesign.Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .frame(width: 34, alignment: .trailing)
            }

            Text(detailText)
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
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

struct HistoryUsageSummaryCard: View {
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Usage event summary"), systemImage: "number")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    SemanticChip(
                        label: model.t(model.selectedHistoryPeriod.label),
                        systemImage: "calendar",
                        role: .neutral
                    )
                }

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: TokenPilotDesign.Spacing.md),
                        GridItem(.flexible(), spacing: TokenPilotDesign.Spacing.md)
                    ],
                    alignment: .leading,
                    spacing: TokenPilotDesign.Spacing.md
                ) {
                    HistoryUsageMetricTile(
                        label: model.t("Total tokens"),
                        value: TokenPilotFormatters.compactNumber(metrics.totalTokens)
                    )
                    HistoryUsageMetricTile(
                        label: model.t("Requests"),
                        value: "\(metrics.requestCount)"
                    )
                    HistoryUsageMetricTile(
                        label: model.t("Input"),
                        value: TokenPilotFormatters.compactNumber(metrics.inputTokens)
                    )
                    HistoryUsageMetricTile(
                        label: model.t("Output"),
                        value: TokenPilotFormatters.compactNumber(metrics.outputTokens)
                    )
                    HistoryUsageMetricTile(
                        label: model.t("Cache tokens"),
                        value: TokenPilotFormatters.compactNumber(metrics.cacheTokens)
                    )
                    HistoryUsageMetricTile(
                        label: model.t("Est. cost"),
                        value: model.formattedCost(metrics.estimatedCostUSD)
                    )
                    HistoryUsageMetricTile(
                        label: model.t("Most used"),
                        value: metrics.mostUsedProvider.map { model.t($0.displayName) } ?? "—"
                    )
                    HistoryUsageMetricTile(
                        label: model.t("Busiest hour"),
                        value: metrics.busiestHour.map { "\($0):00" } ?? "—"
                    )
                }

                if let coverageStart = model.historyCoverageStart {
                    Label(
                        String(format: model.t("Stored history begins %@. Earlier activity is not in these totals."), coverageStart.formatted(.dateTime.month().day().hour().minute())),
                        systemImage: "clock.arrow.circlepath"
                    )
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.text(.secondary))
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(model.t("Usage event summary"))
        .accessibilityValue(accessibilitySummary)
    }

    private var metrics: UsageMetrics {
        model.historyUsage.metrics
    }

    private var accessibilitySummary: String {
        let mostUsed = metrics.mostUsedProvider.map { model.t($0.displayName) } ?? model.t("No data")
        let busiestHour = metrics.busiestHour.map { "\($0):00" } ?? model.t("No data")
        return [
            "\(model.t("Period")) \(model.t(model.selectedHistoryPeriod.label))",
            "\(model.t("Total tokens")) \(TokenPilotFormatters.compactNumber(metrics.totalTokens))",
            "\(model.t("Input")) \(TokenPilotFormatters.compactNumber(metrics.inputTokens))",
            "\(model.t("Output")) \(TokenPilotFormatters.compactNumber(metrics.outputTokens))",
            "\(model.t("Cache tokens")) \(TokenPilotFormatters.compactNumber(metrics.cacheTokens))",
            "\(model.t("Requests")) \(metrics.requestCount)",
            "\(model.t("Most used")) \(mostUsed)",
            "\(model.t("Busiest hour")) \(busiestHour)"
        ].joined(separator: ", ")
    }
}

struct HistoryHourlyActivityCard: View {
    let summary: HourlyActivitySummary
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Hourly activity"), systemImage: "clock.badge")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    if let peakHour = summary.peakHour {
                        Text("\(model.t("Peak")) \(peakHour):00")
                            .font(TokenPilotDesign.Typography.metricSmall)
                            .monospacedDigit()
                            .foregroundStyle(TokenPilotDesign.calm)
                            .lineLimit(1)
                    }
                }

                let peak = summary.buckets.map(\.tokens).max() ?? 0
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .bottom, spacing: TokenPilotDesign.Spacing.xxs) {
                        ForEach(summary.buckets, id: \.hour) { bucket in
                            VStack(spacing: TokenPilotDesign.Spacing.xxs) {
                                RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.xxs, style: .continuous)
                                    .fill(hourColor(bucket, peak: peak))
                                    .frame(width: 8, height: hourHeight(bucket, peak: peak))
                                if bucket.hour % 6 == 0 {
                                    Text("\(bucket.hour)")
                                        .font(TokenPilotDesign.Typography.axis)
                                        .foregroundStyle(TokenPilotDesign.textTertiary)
                                        .lineLimit(1)
                                } else {
                                    Color.clear.frame(height: 9)
                                }
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("\(bucket.hour):00, \(TokenPilotFormatters.compactNumber(bucket.tokens)) \(model.t("tok"))")
                        }
                    }
                }

                Text(model.t("Hours in local time."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textTertiary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func hourHeight(_ bucket: HourlyActivityBucket, peak: Int) -> CGFloat {
        guard peak > 0 else { return 2 }
        let ratio = Double(bucket.tokens) / Double(peak)
        return max(CGFloat(ratio) * 40, 2)
    }

    /// Intensity, not risk. The busiest hour is by definition at ratio 1.0, so painting the top of
    /// the ramp in the danger colour meant a normal working afternoon rendered in the same red the
    /// card above uses for "Critical" quota. This is the heatmap's ramp: it says *how much*, and
    /// leaves *how risky* to the surfaces that actually know.
    private func hourColor(_ bucket: HourlyActivityBucket, peak: Int) -> Color {
        let ratio = peak > 0 ? Double(bucket.tokens) / Double(peak) : 0
        return TokenPilotDesign.activityIntensity(ratio)
    }
}

struct HistoryFiveHourBlocksCard: View {
    let blocks: [FiveHourUsageBlock]
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("5-hour blocks"), systemImage: "clock.fill")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)
                }

                let peak = blocks.map(\.tokens).max() ?? 0
                ForEach(Array(blocks.suffix(12).enumerated()), id: \.element.id) { index, block in
                    HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.sm) {
                        // Proportional: "9월 28일 오후 8:00" is mostly words, and the metric face spread them.
                        Text(blockTimeText(block.start))
                            .font(TokenPilotDesign.Typography.captionStrong)
                            .monospacedDigit()
                            .foregroundStyle(TokenPilotDesign.textSecondary)
                            .frame(width: 108, alignment: .leading)
                            .lineLimit(1)

                        GeometryReader { proxy in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(TokenPilotDesign.surface(.separator))
                                    .frame(width: proxy.size.width)
                                Capsule()
                                    .fill(blockColor(block, peak: peak))
                                    .frame(width: max(proxy.size.width * blockWidth(block, peak: peak), 2))
                            }
                        }
                        .frame(height: 8)

                        Text(TokenPilotFormatters.compactNumber(block.tokens))
                            .font(TokenPilotDesign.Typography.metricSmall)
                            .monospacedDigit()
                            .foregroundStyle(TokenPilotDesign.textPrimary)
                            .frame(width: 56, alignment: .trailing)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(blockTimeText(block.start)), \(TokenPilotFormatters.compactNumber(block.tokens)) \(model.t("tok"))")
                }

                Text(model.t("Fixed 5-hour buckets aligned to local midnight, oldest first."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textTertiary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func blockTimeText(_ start: Date) -> String {
        LocalizedDateLabels.dayAndTime(for: start, language: model.settings.localization.language)
    }

    private func blockWidth(_ block: FiveHourUsageBlock, peak: Int) -> Double {
        guard peak > 0 else { return 0 }
        return Double(block.tokens) / Double(peak)
    }

    /// See `hourColor`: these bars report volume, and the app's risk colours belong to quota.
    private func blockColor(_ block: FiveHourUsageBlock, peak: Int) -> Color {
        let ratio = peak > 0 ? Double(block.tokens) / Double(peak) : 0
        return TokenPilotDesign.activityIntensity(ratio)
    }
}

struct HistoryCostEfficiencyCard: View {
    let efficiency: CostEfficiencySummary
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Cost efficiency"), systemImage: "centsign.circle")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    if let costPerRequest = efficiency.costPerRequestUSD {
                        Text("\(model.formattedCost(costPerRequest)) / \(model.t("request"))")
                            .font(TokenPilotDesign.Typography.metricSmall)
                            .monospacedDigit()
                            .foregroundStyle(TokenPilotDesign.textSecondary)
                            .lineLimit(1)
                    }
                }

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: TokenPilotDesign.Spacing.md),
                        GridItem(.flexible(), spacing: TokenPilotDesign.Spacing.md),
                        GridItem(.flexible(), spacing: TokenPilotDesign.Spacing.md)
                    ],
                    alignment: .leading,
                    spacing: TokenPilotDesign.Spacing.md
                ) {
                    HistoryUsageMetricTile(
                        label: model.t("Per request"),
                        value: tokensPerRequestText
                    )
                    HistoryUsageMetricTile(
                        label: model.t("Output share"),
                        value: "\(outputRatioPercent)%"
                    )
                    HistoryUsageMetricTile(
                        label: model.t("Total cost"),
                        value: totalCostText
                    )
                }

                Text(model.t("Averages over local activity; recorded cost only. Not provider quota."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textTertiary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            "\(model.t("Cost efficiency")), \(model.t("Per request")) \(tokensPerRequestText), " +
            "\(model.t("Output share")) \(outputRatioPercent)%, \(model.t("Total cost")) \(totalCostText)"
        )
    }

    private var tokensPerRequestText: String {
        guard efficiency.requestCount > 0 else { return "—" }
        return TokenPilotFormatters.compactNumber(Int(efficiency.tokensPerRequest.rounded())) + " " + model.t("tok")
    }

    private var outputRatioPercent: Int {
        Int((efficiency.outputTokenRatio * 100).rounded())
    }

    private var totalCostText: String {
        guard let total = efficiency.totalCostUSD else { return "—" }
        return model.formattedCost(total)
    }
}

struct HistoryBudgetHistoryCard: View {
    let trend: BudgetHistoryTrend
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Budget history"), systemImage: "chart.bar.fill")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Text("\(trend.exceededCount) \(model.t("exceeded"))")
                        .font(TokenPilotDesign.Typography.metricSmall)
                        .monospacedDigit()
                        .foregroundStyle(trend.exceededCount > 0 ? TokenPilotDesign.status(.warning) : TokenPilotDesign.textSecondary)
                        .lineLimit(1)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .bottom, spacing: TokenPilotDesign.Spacing.xxs) {
                        ForEach(trend.days) { day in
                            VStack(spacing: TokenPilotDesign.Spacing.xxs) {
                                RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.xxs, style: .continuous)
                                    .fill(budgetBarColor(day))
                                    .frame(width: 10, height: budgetBarHeight(day))
                                Text(LocalizedDateLabels.weekday(englishAbbreviation: day.dayLabel, language: model.settings.localization.language))
                                    .font(TokenPilotDesign.Typography.axis)
                                    .foregroundStyle(TokenPilotDesign.textTertiary)
                                    .lineLimit(1)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("\(day.dayLabel), \(TokenPilotFormatters.compactNumber(day.tokens)) \(model.t("tok")), \(day.percent)%")
                        }
                    }
                }
                .frame(height: 34)
                .padding(.top, TokenPilotDesign.Spacing.xxs)

                Text(model.t("Daily local tokens vs the configured daily budget. Not provider quota."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textTertiary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            "\(model.t("Budget history")): \(trend.exceededCount) \(model.t("exceeded")), \(trend.activeDayCount) \(model.t("active days"))"
        )
    }

    private func budgetBarHeight(_ day: DailyBudgetUsage) -> CGFloat {
        guard day.hasActivity else { return 2 }
        return max(CGFloat(day.percent) * 0.3, 2)
    }

    private func budgetBarColor(_ day: DailyBudgetUsage) -> Color {
        guard day.hasActivity else { return TokenPilotDesign.surface(.separator).opacity(0.5) }
        if day.exceeded { return TokenPilotDesign.status(.danger) }
        if day.percent >= 80 { return TokenPilotDesign.status(.warning) }
        return TokenPilotDesign.trust
    }
}

struct HistoryProviderCacheCard: View {
    let summary: ProviderCacheEfficiencySummary
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Cache by provider"), systemImage: "square.stack.3d.up")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)
                }

                VStack(spacing: TokenPilotDesign.Spacing.sm) {
                    ForEach(summary.providers.prefix(6)) { row in
                        providerRow(row)
                    }
                }

                Text(model.t("Share of context reads served from cache per provider. Local activity; cache discount ratios vary by provider."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textTertiary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.t("Cache by provider"))
    }

    private func providerRow(_ row: ProviderCacheEfficiency) -> some View {
        HStack(spacing: TokenPilotDesign.Spacing.sm) {
            Text(model.providerDisplayName(row.provider))
                .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                .lineLimit(1)
                .frame(width: 90, alignment: .leading)

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(TokenPilotDesign.surface(.separator))
                        .frame(width: proxy.size.width)
                    Capsule()
                        .fill(hitRateColor(row.hitRate))
                        .frame(width: max(proxy.size.width * CGFloat(row.hitRate), 2))
                }
            }
            .frame(height: 8)

            Text("\(Int((row.hitRate * 100).rounded()))%")
                .font(TokenPilotDesign.Typography.metricSmall)
                .monospacedDigit()
                .foregroundStyle(hitRateColor(row.hitRate))
                .frame(width: 34, alignment: .trailing)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(model.providerDisplayName(row.provider)), \(Int((row.hitRate * 100).rounded()))%")
    }

    private func hitRateColor(_ rate: Double) -> Color {
        if rate >= 0.6 { return TokenPilotDesign.calm }
        if rate >= 0.3 { return TokenPilotDesign.status(.warning) }
        return TokenPilotDesign.status(.danger)
    }
}

struct HistoryCacheEfficiencyCard: View {
    let efficiency: CacheEfficiencySummary
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Cache efficiency"), systemImage: "arrow.triangle.2.circlepath")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Text(hitRateText)
                        .font(TokenPilotDesign.Typography.metricCompact)
                        .monospacedDigit()
                        .foregroundStyle(hitRateColor)
                        .lineLimit(1)
                }

                ProgressLine(
                    percent: hitRatePercent,
                    color: hitRateColor,
                    accessibilityLabel: model.t("Cache hit rate"),
                    accessibilityValue: "\(hitRatePercent)%"
                )

                HStack(spacing: TokenPilotDesign.Spacing.lg) {
                    Text("\(model.t("Read")) \(TokenPilotFormatters.compactNumber(efficiency.cacheReadTokens))")
                    Text("\(model.t("Write")) \(TokenPilotFormatters.compactNumber(efficiency.cacheCreationTokens))")
                }
                .font(TokenPilotDesign.Typography.caption)
                .monospacedDigit()
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .lineLimit(1)

                if model.cacheTrend.days.contains(where: { $0.hasActivity }) {
                    HStack(alignment: .bottom, spacing: TokenPilotDesign.Spacing.xxs) {
                        ForEach(model.cacheTrend.days, id: \.dayLabel) { day in
                            VStack(spacing: TokenPilotDesign.Spacing.xxs) {
                                RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.xxs, style: .continuous)
                                    .fill(trendBarColor(day))
                                    .frame(width: 10, height: trendBarHeight(day))
                                Text(LocalizedDateLabels.weekday(englishAbbreviation: day.dayLabel, language: model.settings.localization.language))
                                    .font(TokenPilotDesign.Typography.axis)
                                    .foregroundStyle(TokenPilotDesign.textTertiary)
                                    .lineLimit(1)
                            }
                            .accessibilityElement(children: .combine)
                            .accessibilityLabel("\(day.dayLabel), \(Int((day.hitRate * 100).rounded()))%")
                        }
                    }
                    .padding(.top, TokenPilotDesign.Spacing.xxs)
                }

                if model.cacheTrend.isDegrading {
                    Label(model.t("Cache hit rate is degrading"), systemImage: "exclamationmark.triangle.fill")
                        .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                        .foregroundStyle(TokenPilotDesign.status(.warning))
                        .lineLimit(1)
                }

                Text(model.t("Share of context reads served from cache. Local activity; cache discount ratios vary by provider."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textTertiary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(model.t("Cache efficiency")): \(hitRateText), " +
            "\(model.t("Read")) \(TokenPilotFormatters.compactNumber(efficiency.cacheReadTokens)), " +
            "\(model.t("Write")) \(TokenPilotFormatters.compactNumber(efficiency.cacheCreationTokens))"
        )
    }

    private var hitRatePercent: Int {
        Int((efficiency.cacheHitRate * 100).rounded())
    }

    private var hitRateText: String {
        "\(hitRatePercent)%"
    }

    private var hitRateColor: Color {
        switch hitRatePercent {
        case 60...: return TokenPilotDesign.calm
        case 30..<60: return TokenPilotDesign.status(.warning)
        default: return TokenPilotDesign.textTertiary
        }
    }

    private func trendBarHeight(_ day: DailyCacheRate) -> CGFloat {
        guard day.hasActivity else { return 2 }
        return max(CGFloat(day.hitRate) * 24, 2)
    }

    private func trendBarColor(_ day: DailyCacheRate) -> Color {
        guard day.hasActivity else { return TokenPilotDesign.surface(.separator).opacity(0.5) }
        if day.hitRate >= 0.6 { return TokenPilotDesign.calm }
        if day.hitRate >= 0.3 { return TokenPilotDesign.status(.warning) }
        return TokenPilotDesign.status(.danger)
    }
}

struct HistoryUsageMetricTile: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xxs) {
            MetricValueText(value: value, figureFont: TokenPilotDesign.Typography.metric, wordFont: TokenPilotDesign.Typography.metricWord)
                .monospacedDigit()
                .foregroundStyle(TokenPilotDesign.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            Text(label)
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
        }
        .padding(.horizontal, TokenPilotDesign.Spacing.sm)
        .padding(.vertical, TokenPilotDesign.Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(TokenPilotDesign.surface(.cardMuted))
        .clipShape(RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous))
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

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact, surface: .cardMuted) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Export"), systemImage: "square.and.arrow.down")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Picker(model.t("Format"), selection: $model.exportFormat) {
                        ForEach(UsageExportFormat.allCases) { format in
                            Text(format.rawValue.uppercased()).tag(format)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 112)
                    .focusable()

                    Button(model.t("Export…")) { model.exportHistory() }
                        .tokenPilotProminentGlassButton(tint: TokenPilotDesign.trust)
                        .controlSize(.small)
                        .focusable()
                }

                Text(privacyCopy)
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: TokenPilotDesign.Spacing.sm) {
                    Button {
                        showingSharePreview = true
                    } label: {
                        Label(model.t("Preview & Save"), systemImage: "macwindow")
                            .lineLimit(1)
                    }
                    .tokenPilotGlassButton()
                    .controlSize(.small)
                    .focusable()

                    Spacer(minLength: 0)

                    Button {
                        model.copyUsageShareCardToPasteboard()
                    } label: {
                        Label(model.t("Copy Share Card"), systemImage: "photo.on.rectangle.angled")
                            .lineLimit(1)
                    }
                    .tokenPilotGlassButton()
                    .controlSize(.small)
                    .focusable()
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

private struct ShareCardPreviewSheet: View {
    @ObservedObject var model: TokenPilotViewModel
    @Binding var isPresented: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
            HStack {
                Text(model.t("Share Card Preview"))
                    .font(TokenPilotDesign.Typography.cardTitle)
                    .foregroundStyle(TokenPilotDesign.text(.primary))

                Spacer(minLength: 8)

                Picker(model.t("Share Card Preview"), selection: $model.shareCardTheme) {
                    ForEach(ShareCardTheme.allCases) { theme in
                        Text(model.t(theme.labelKey)).tag(theme)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 140)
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
                Button(model.t("Save PNG…")) {
                    model.saveUsageShareCardPNG(theme: model.shareCardTheme)
                }
                .tokenPilotGlassButton()
                .controlSize(.small)

                Button(model.t("Copy Share Card")) {
                    model.copyUsageShareCardToPasteboard(theme: model.shareCardTheme)
                    isPresented = false
                }
                .tokenPilotProminentGlassButton(tint: TokenPilotDesign.trust)
                .controlSize(.small)

                Spacer(minLength: 0)

                Button(model.t("Done")) {
                    isPresented = false
                }
                .tokenPilotGlassButton()
                .controlSize(.small)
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
