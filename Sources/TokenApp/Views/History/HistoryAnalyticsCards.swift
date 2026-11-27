import SwiftUI
import TokenCore

struct HistoryRequestTrendCard: View {
    let trend: RequestHistoryTrend
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    private var peakCount: Int {
        max(trend.days.map(\.requestCount).max() ?? 0, 1)
    }

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Requests trend"), systemImage: "bolt.badge.clock")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Text(TokenPilotFormatters.compactNumber(trend.totalRequests))
                        .font(TokenPilotDesign.Typography.metricCompact)
                        .monospacedDigit()
                        .foregroundStyle(palette.text(.secondary))
                        .lineLimit(1)
                }

                VStack(spacing: 0) {
                    HStack(alignment: .bottom, spacing: TokenPilotDesign.Spacing.sm) {
                        ForEach(trend.days) { bar in
                            let isPeak = bar.requestCount == peakCount && bar.requestCount > 0
                            GeometryReader { geometry in
                                VStack(spacing: 2) {
                                    Spacer(minLength: 0)
                                    if isPeak {
                                        Circle()
                                            .fill(palette.status(.calm))
                                            .frame(width: 3.5, height: 3.5)
                                    }
                                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: isPeak
                                                    ? [palette.status(.calm), palette.status(.calm).opacity(0.55)]
                                                    : [palette.status(.goal).opacity(0.72), palette.status(.trust).opacity(0.32)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .frame(height: max(geometry.size.height * fillRatio(bar), bar.requestCount > 0 ? 3 : 1))
                                        .shadow(color: palette.status(.calm).opacity(isPeak ? 0.35 : 0), radius: 4)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 40)

                    Rectangle()
                        .fill(palette.separatorColor)
                        .frame(height: 0.5)
                        .padding(.top, 2)

                    HStack(spacing: TokenPilotDesign.Spacing.sm) {
                        ForEach(trend.days) { bar in
                            Text(LocalizedDateLabels.weekday(englishAbbreviation: bar.dayLabel, language: model.settings.localization.language))
                                .font(TokenPilotDesign.Typography.micro)
                                .foregroundStyle(palette.text(.secondary))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.top, TokenPilotDesign.Spacing.xxs)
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

                if !summaryText.isEmpty {
                    Text(summaryText)
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(palette.text(.secondary))
                        .lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(model.t("Requests trend")), \(TokenPilotFormatters.compactNumber(trend.totalRequests))")
    }

    private func fillRatio(_ bar: DailyRequestBar) -> Double {
        guard bar.requestCount > 0 else { return 0 }
        return max(Double(bar.requestCount) / Double(peakCount), 0.08)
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
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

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
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Monthly trend"), systemImage: "chart.bar.xaxis")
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

                VStack(spacing: 0) {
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
                    .frame(height: 44)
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
    @Environment(\.tokenPilotSemanticPalette) private var palette

    private var fillRatio: Double {
        guard bar.tokens > 0 else { return 0 }
        return max(Double(bar.tokens) / Double(peakTokens), 0.08)
    }

    var body: some View {
        let accent = (isHovered || isPeak) ? palette.status(.calm) : palette.status(.goal).opacity(0.75)
        let bottom = (isHovered || isPeak) ? palette.status(.calm).opacity(0.52) : palette.status(.trust).opacity(0.32)
        VStack(spacing: 0) {
            GeometryReader { geometry in
                VStack(spacing: 2) {
                    Spacer(minLength: 0)
                    if isHovered || isPeak {
                        Circle()
                            .fill(accent)
                            .frame(width: 3.5, height: 3.5)
                    }
                    RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                        .fill(LinearGradient(colors: [accent, bottom], startPoint: .top, endPoint: .bottom))
                        .frame(height: max(geometry.size.height * fillRatio, bar.tokens > 0 ? 3 : 1))
                }
                .frame(maxWidth: .infinity)
            }

            Rectangle()
                .fill(palette.separatorColor)
                .frame(height: 0.5)
                .padding(.top, 2)

            Text(monthLabelText)
                .font(TokenPilotDesign.Typography.micro)
                .foregroundStyle(isHovered ? palette.text(.primary) : palette.text(.secondary))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, TokenPilotDesign.Spacing.xxs)
        }
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.xs, style: .continuous)
                .fill(isHovered ? palette.surface(.chip).opacity(0.5) : Color.clear)
        )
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

struct HistoryHourlyActivityCard: View {
    let summary: HourlyActivitySummary
    @ObservedObject var model: TokenPilotViewModel
    @State private var hoveredHour: Int?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Hourly activity"), systemImage: "clock.badge")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    if let hoveredHour,
                       let bucket = summary.buckets.first(where: { $0.hour == hoveredHour }) {
                        Text("\(hoveredHour):00 · \(TokenPilotFormatters.compactNumber(bucket.tokens)) \(model.t("tok"))")
                            .font(TokenPilotDesign.Typography.metricSmall)
                            .monospacedDigit()
                            .foregroundStyle(palette.text(.primary))
                            .lineLimit(1)
                    } else if let peakHour = summary.peakHour {
                        Text("\(model.t("Peak")) \(peakHour):00")
                            .font(TokenPilotDesign.Typography.metricSmall)
                            .monospacedDigit()
                            .foregroundStyle(palette.status(.calm))
                            .lineLimit(1)
                    }
                }

                let peak = summary.buckets.map(\.tokens).max() ?? 0
                VStack(spacing: 0) {
                    HStack(alignment: .bottom, spacing: 2) {
                        ForEach(summary.buckets, id: \.hour) { bucket in
                            let isHovered = hoveredHour == bucket.hour
                            RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            hourTopColor(bucket, peak: peak, isHovered: isHovered),
                                            hourBottomColor(bucket, peak: peak, isHovered: isHovered)
                                        ],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(maxWidth: .infinity)
                                .frame(height: hourHeight(bucket, peak: peak))
                                .shadow(
                                    color: isHovered ? palette.status(.calm).opacity(0.45) : .clear,
                                    radius: 4
                                )
                                .contentShape(Rectangle())
                                .onHover { hovering in
                                    hoveredHour = hovering ? bucket.hour : (hoveredHour == bucket.hour ? nil : hoveredHour)
                                }
                                .accessibilityElement(children: .combine)
                                .accessibilityLabel("\(bucket.hour):00, \(TokenPilotFormatters.compactNumber(bucket.tokens)) \(model.t("tok"))")
                        }
                    }

                    Rectangle()
                        .fill(palette.separatorColor)
                        .frame(height: 0.5)
                        .padding(.top, 2)

                    HStack(spacing: 2) {
                        ForEach(summary.buckets, id: \.hour) { bucket in
                            Group {
                                if bucket.hour % 6 == 0 {
                                    Text("\(bucket.hour)")
                                        .font(TokenPilotDesign.Typography.axis)
                                        .monospacedDigit()
                                        .foregroundStyle(palette.text(.tertiary))
                                        .lineLimit(1)
                                } else {
                                    Color.clear.frame(height: 9)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.top, TokenPilotDesign.Spacing.xxs)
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

                Text(model.t("Hours in local time."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(palette.text(.tertiary))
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

    private func hourTopColor(_ bucket: HourlyActivityBucket, peak: Int, isHovered: Bool) -> Color {
        if isHovered { return palette.status(.calm) }
        let ratio = peak > 0 ? Double(bucket.tokens) / Double(peak) : 0
        return TokenPilotDesign.activityIntensity(ratio)
    }

    private func hourBottomColor(_ bucket: HourlyActivityBucket, peak: Int, isHovered: Bool) -> Color {
        if isHovered { return palette.status(.calm).opacity(0.45) }
        guard peak > 0, bucket.tokens > 0 else { return palette.surface(.separator).opacity(0.45) }
        return hourTopColor(bucket, peak: peak, isHovered: false).opacity(0.48)
    }
}

struct HistoryFiveHourBlocksCard: View {
    let blocks: [FiveHourUsageBlock]
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("5-hour blocks"), systemImage: "clock.fill")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)
                }

                let peak = blocks.map(\.tokens).max() ?? 0
                ForEach(Array(blocks.suffix(12)), id: \.id) { block in
                    HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.sm) {
                        Text(blockTimeText(block.start))
                            .font(TokenPilotDesign.Typography.captionStrong)
                            .monospacedDigit()
                            .foregroundStyle(palette.text(.secondary))
                            .frame(width: 108, alignment: .leading)
                            .lineLimit(1)

                        CockpitSegmentedBar(
                            percent: blockPercent(block, peak: peak),
                            color: blockColor(block, peak: peak),
                            height: 6,
                            showThresholdTicks: false,
                            accessibilityLabel: blockTimeText(block.start),
                            accessibilityValue: "\(TokenPilotFormatters.compactNumber(block.tokens)) \(model.t("tok"))"
                        )

                        Text(TokenPilotFormatters.compactNumber(block.tokens))
                            .font(TokenPilotDesign.Typography.metricSmall)
                            .monospacedDigit()
                            .foregroundStyle(palette.text(.primary))
                            .frame(width: 56, alignment: .trailing)
                            .lineLimit(1)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("\(blockTimeText(block.start)), \(TokenPilotFormatters.compactNumber(block.tokens)) \(model.t("tok"))")
                }

                Text(model.t("Fixed 5-hour buckets aligned to local midnight, oldest first."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(palette.text(.tertiary))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func blockTimeText(_ start: Date) -> String {
        LocalizedDateLabels.dayAndTime(for: start, language: model.settings.localization.language)
    }

    private func blockPercent(_ block: FiveHourUsageBlock, peak: Int) -> Int {
        guard peak > 0, block.tokens > 0 else { return 0 }
        return max(Int((Double(block.tokens) / Double(peak) * 100).rounded()), 2)
    }

    private func blockColor(_ block: FiveHourUsageBlock, peak: Int) -> Color {
        let ratio = peak > 0 ? Double(block.tokens) / Double(peak) : 0
        return TokenPilotDesign.activityIntensity(ratio)
    }
}

struct HistoryCostEfficiencyCard: View {
    let efficiency: CostEfficiencySummary
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Cost efficiency"), systemImage: "centsign.circle")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    if let costPerRequest = efficiency.costPerRequestUSD {
                        Text("\(model.formattedCost(costPerRequest)) / \(model.t("request"))")
                            .font(TokenPilotDesign.Typography.metricSmall)
                            .monospacedDigit()
                            .foregroundStyle(palette.text(.secondary))
                            .lineLimit(1)
                    }
                }

                CockpitTelemetryStrip(cells: [
                    CockpitTelemetryCell(
                        id: "perRequest",
                        label: model.t("Per request"),
                        value: tokensPerRequestText
                    ),
                    CockpitTelemetryCell(
                        id: "outputShare",
                        label: model.t("Output share"),
                        value: "\(outputRatioPercent)%"
                    ),
                    CockpitTelemetryCell(
                        id: "totalCost",
                        label: model.t("Total cost"),
                        value: totalCostText
                    )
                ])

                Text(model.t("Averages over local activity; recorded cost only. Not provider quota."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(palette.text(.tertiary))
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

struct HistorySpendForecastCard: View {
    let forecast: SpendForecastSummary
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.tokenPilotSemanticPalette) private var palette

    private var monthElapsedPercent: Int {
        min(max(Int((Double(forecast.elapsedDaysInMonth) / Double(forecast.totalDaysInMonth) * 100).rounded()), 1), 100)
    }

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Spend forecast"), systemImage: "chart.line.uptrend.xyaxis")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    SemanticChip(
                        label: "\(forecast.elapsedDaysInMonth)/\(forecast.totalDaysInMonth)d",
                        systemImage: "calendar",
                        role: .neutral
                    )
                }

                CockpitTelemetryStrip(cells: forecastCells, frameless: true)

                CockpitSegmentedBar(
                    percent: monthElapsedPercent,
                    color: palette.status(.goal),
                    height: 5,
                    showThresholdTicks: true,
                    accessibilityLabel: model.t("Spend forecast"),
                    accessibilityValue: "\(monthElapsedPercent)%"
                )

                Text(model.t("Based on month-to-date local activity; estimated only, not provider billing."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(palette.text(.tertiary))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.t("Spend forecast"))
    }

    private var forecastCells: [CockpitTelemetryCell] {
        var cells: [CockpitTelemetryCell] = [
            CockpitTelemetryCell(
                id: "mtd",
                label: model.t("Month-to-date"),
                value: model.formattedCost(forecast.monthToDateCostUSD)
            )
        ]

        if let projected = forecast.projectedMonthEndCostUSD {
            cells.append(
                CockpitTelemetryCell(
                    id: "projected",
                    label: model.t("Projected month-end"),
                    value: "\(model.formattedCost(projected)) \(model.t("est."))",
                    valueColor: palette.status(.goal)
                )
            )
        }

        if let savings = forecast.estimatedCacheSavingsUSD {
            cells.append(
                CockpitTelemetryCell(
                    id: "savings",
                    label: model.t("Est. cache savings"),
                    value: model.formattedCost(savings),
                    valueColor: palette.status(.calm)
                )
            )
        }

        return cells
    }
}

struct HistoryBudgetHistoryCard: View {
    let trend: BudgetHistoryTrend
    @ObservedObject var model: TokenPilotViewModel
    @State private var hoveredDayLabel: String?
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        let language = model.settings.localization.language
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Budget history"), systemImage: "chart.bar.fill")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    if let hoveredDayLabel,
                       let hoveredDay = trend.days.first(where: { $0.dayLabel == hoveredDayLabel }) {
                        let dayName = LocalizedDateLabels.weekday(englishAbbreviation: hoveredDay.dayLabel, language: language)
                        Text("\(dayName) · \(TokenPilotFormatters.compactNumber(hoveredDay.tokens)) \(model.t("tok")) (\(hoveredDay.percent)%)")
                            .font(TokenPilotDesign.Typography.metricSmall)
                            .monospacedDigit()
                            .foregroundStyle(palette.text(.primary))
                            .lineLimit(1)
                    } else {
                        Text("\(trend.exceededCount) \(model.t("exceeded"))")
                            .font(TokenPilotDesign.Typography.metricSmall)
                            .monospacedDigit()
                            .foregroundStyle(trend.exceededCount > 0 ? palette.status(.warning) : palette.text(.secondary))
                            .lineLimit(1)
                    }
                }

                VStack(spacing: 0) {
                    HStack(alignment: .bottom, spacing: TokenPilotDesign.Spacing.xs) {
                        ForEach(trend.days) { day in
                            let isHovered = hoveredDayLabel == day.dayLabel
                            let barColor = budgetBarColor(day, isHovered: isHovered)
                            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.xs, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [barColor, barColor.opacity(day.hasActivity ? 0.45 : 1.0)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(maxWidth: .infinity)
                                .frame(height: budgetBarHeight(day))
                                .contentShape(Rectangle())
                                .onHover { hovering in
                                    hoveredDayLabel = hovering ? day.dayLabel : (hoveredDayLabel == day.dayLabel ? nil : hoveredDayLabel)
                                }
                                .accessibilityElement(children: .combine)
                                .accessibilityLabel("\(day.dayLabel), \(TokenPilotFormatters.compactNumber(day.tokens)) \(model.t("tok")), \(day.percent)%")
                        }
                    }

                    Rectangle()
                        .fill(palette.separatorColor)
                        .frame(height: 0.5)
                        .padding(.top, 2)

                    HStack(spacing: TokenPilotDesign.Spacing.xs) {
                        ForEach(trend.days) { day in
                            Text(LocalizedDateLabels.weekday(englishAbbreviation: day.dayLabel, language: language))
                                .font(TokenPilotDesign.Typography.axis)
                                .foregroundStyle(hoveredDayLabel == day.dayLabel ? palette.text(.primary) : palette.text(.tertiary))
                                .lineLimit(1)
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.top, TokenPilotDesign.Spacing.xxs)
                }
                .padding(.top, TokenPilotDesign.Spacing.xxs)

                Text(model.t("Daily local tokens vs the configured daily budget. Not provider quota."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(palette.text(.tertiary))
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
        return max(CGFloat(min(day.percent, 120)) * 0.3, 3)
    }

    private func budgetBarColor(_ day: DailyBudgetUsage, isHovered: Bool) -> Color {
        if isHovered { return palette.status(.calm) }
        guard day.hasActivity else { return palette.surface(.separator).opacity(0.5) }
        if day.exceeded { return palette.status(.danger) }
        if day.percent >= 80 { return palette.status(.warning) }
        return palette.status(.trust)
    }
}

struct HistoryProviderCacheCard: View {
    let summary: ProviderCacheEfficiencySummary
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Cache by provider"), systemImage: "square.stack.3d.up")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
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
                    .foregroundStyle(palette.text(.tertiary))
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.t("Cache by provider"))
    }

    private func providerRow(_ row: ProviderCacheEfficiency) -> some View {
        let hitPercent = Int((row.hitRate * 100).rounded())
        return HStack(spacing: TokenPilotDesign.Spacing.sm) {
            HStack(spacing: 5) {
                Circle()
                    .fill(palette.accent(for: row.provider))
                    .frame(width: 6, height: 6)
                    .accessibilityHidden(true)

                Text(model.providerDisplayName(row.provider))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    .foregroundStyle(palette.text(.primary))
                    .lineLimit(1)
            }
            .frame(width: 96, alignment: .leading)

            CockpitSegmentedBar(
                percent: hitPercent,
                color: hitRateColor(row.hitRate),
                height: 6,
                showThresholdTicks: false,
                accessibilityLabel: model.providerDisplayName(row.provider),
                accessibilityValue: "\(hitPercent)%"
            )

            Text("\(hitPercent)%")
                .font(TokenPilotDesign.Typography.metricSmall)
                .monospacedDigit()
                .foregroundStyle(hitRateColor(row.hitRate))
                .frame(width: 34, alignment: .trailing)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(model.providerDisplayName(row.provider)), \(hitPercent)%")
    }

    private func hitRateColor(_ rate: Double) -> Color {
        if rate >= 0.6 { return palette.status(.calm) }
        if rate >= 0.3 { return palette.status(.warning) }
        return palette.status(.danger)
    }
}

struct HistoryCacheEfficiencyCard: View {
    let efficiency: CacheEfficiencySummary
    @ObservedObject var model: TokenPilotViewModel
    @State private var hoveredDayLabel: String?
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        let language = model.settings.localization.language
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Cache efficiency"), systemImage: "arrow.triangle.2.circlepath")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    if let hoveredDayLabel,
                       let hoveredDay = model.cacheTrend.days.first(where: { $0.dayLabel == hoveredDayLabel }) {
                        let dayName = LocalizedDateLabels.weekday(englishAbbreviation: hoveredDay.dayLabel, language: language)
                        Text("\(dayName) · \(Int((hoveredDay.hitRate * 100).rounded()))%")
                            .font(TokenPilotDesign.Typography.metricCompact)
                            .monospacedDigit()
                            .foregroundStyle(palette.text(.primary))
                            .lineLimit(1)
                    } else {
                        Text(hitRateText)
                            .font(TokenPilotDesign.Typography.metricCompact)
                            .monospacedDigit()
                            .foregroundStyle(hitRateColor)
                            .lineLimit(1)
                    }
                }

                CockpitSegmentedBar(
                    percent: hitRatePercent,
                    color: hitRateColor,
                    height: 6,
                    accessibilityLabel: model.t("Cache hit rate"),
                    accessibilityValue: "\(hitRatePercent)%"
                )

                HStack(spacing: TokenPilotDesign.Spacing.lg) {
                    Text("\(model.t("Read")) \(TokenPilotFormatters.compactNumber(efficiency.cacheReadTokens))")
                    Text("\(model.t("Write")) \(TokenPilotFormatters.compactNumber(efficiency.cacheCreationTokens))")
                }
                .font(TokenPilotDesign.Typography.caption)
                .monospacedDigit()
                .foregroundStyle(palette.text(.secondary))
                .lineLimit(1)

                if model.cacheTrend.days.contains(where: { $0.hasActivity }) {
                    VStack(spacing: 0) {
                        HStack(alignment: .bottom, spacing: TokenPilotDesign.Spacing.xs) {
                            ForEach(model.cacheTrend.days, id: \.dayLabel) { day in
                                let isHovered = hoveredDayLabel == day.dayLabel
                                let barColor = trendBarColor(day, isHovered: isHovered)
                                RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.xs, style: .continuous)
                                    .fill(
                                        LinearGradient(
                                            colors: [barColor, barColor.opacity(day.hasActivity ? 0.45 : 1.0)],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        )
                                    )
                                    .frame(maxWidth: .infinity)
                                    .frame(height: trendBarHeight(day))
                                    .contentShape(Rectangle())
                                    .onHover { hovering in
                                        hoveredDayLabel = hovering ? day.dayLabel : (hoveredDayLabel == day.dayLabel ? nil : hoveredDayLabel)
                                    }
                                    .accessibilityElement(children: .combine)
                                    .accessibilityLabel("\(day.dayLabel), \(Int((day.hitRate * 100).rounded()))%")
                            }
                        }

                        Rectangle()
                            .fill(palette.separatorColor)
                            .frame(height: 0.5)
                            .padding(.top, 2)

                        HStack(spacing: TokenPilotDesign.Spacing.xs) {
                            ForEach(model.cacheTrend.days, id: \.dayLabel) { day in
                                Text(LocalizedDateLabels.weekday(englishAbbreviation: day.dayLabel, language: language))
                                    .font(TokenPilotDesign.Typography.axis)
                                    .foregroundStyle(hoveredDayLabel == day.dayLabel ? palette.text(.primary) : palette.text(.tertiary))
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .padding(.top, TokenPilotDesign.Spacing.xxs)
                    }
                    .padding(.top, TokenPilotDesign.Spacing.xxs)
                }

                if model.cacheTrend.isDegrading {
                    Label(model.t("Cache hit rate is degrading"), systemImage: "exclamationmark.triangle.fill")
                        .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                        .foregroundStyle(palette.status(.warning))
                        .lineLimit(1)
                }

                Text(model.t("Share of context reads served from cache. Local activity; cache discount ratios vary by provider."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(palette.text(.tertiary))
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
        case 60...: return palette.status(.calm)
        case 30..<60: return palette.status(.warning)
        default: return palette.text(.tertiary)
        }
    }

    private func trendBarHeight(_ day: DailyCacheRate) -> CGFloat {
        guard day.hasActivity else { return 2 }
        return max(CGFloat(day.hitRate) * 28, 3)
    }

    private func trendBarColor(_ day: DailyCacheRate, isHovered: Bool) -> Color {
        if isHovered { return palette.status(.goal) }
        guard day.hasActivity else { return palette.surface(.separator).opacity(0.5) }
        if day.hitRate >= 0.6 { return palette.status(.calm) }
        if day.hitRate >= 0.3 { return palette.status(.warning) }
        return palette.status(.danger)
    }
}

struct HistoryModelBreakdownCard: View {
    let shares: [ModelUsageShare]
    @ObservedObject var model: TokenPilotViewModel

    @State private var showingAllModels = false
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride
    @Environment(\.tokenPilotSemanticPalette) private var palette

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
                        HistoryModelRow(share: share, model: model)
                    }
                }

                if hasMore {
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) { showingAllModels.toggle() }
                    } label: {
                        Text(showingAllModels ? model.t("Show fewer models") : model.t("Show all models"))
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
        .accessibilityLabel(model.t("Models"))
    }
}

private struct HistoryModelRow: View {
    let share: ModelUsageShare
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        let accent = palette.accent(for: share.provider)
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.sm) {
                Circle()
                    .fill(accent)
                    .frame(width: 7, height: 7)

                Text(share.model)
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
                    accessibilityLabel: share.model,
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
