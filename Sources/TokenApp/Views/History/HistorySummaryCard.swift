import SwiftUI
import TokenCore

struct HistoryUsageSummaryCard: View {
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        let heroGlow = metrics.mostUsedProvider.map { palette.accent(for: $0) } ?? palette.status(.goal)
        GlassCard(
            padding: 16,
            surface: .cardElevated,
            cornerRadius: TokenPilotDesign.Radius.lg,
            accentGlow: heroGlow
        ) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Usage event summary"), systemImage: "number")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    if let paceDelta = model.spendForecast.todayVsSevenDayAveragePercent {
                        SemanticChip(
                            label: "\(paceDelta >= 0 ? "+" : "")\(paceDelta)% vs 7d",
                            role: paceDelta > 50 ? .warning : .neutral
                        )
                    }

                    SemanticChip(
                        label: model.t(model.selectedHistoryPeriod.label),
                        systemImage: "calendar",
                        role: .neutral
                    )
                }

                HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.md) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.t("Total tokens"))
                            .font(TokenPilotDesign.Typography.micro)
                            .foregroundStyle(palette.text(.tertiary))
                            .lineLimit(1)

                        Text(TokenPilotFormatters.compactNumber(metrics.totalTokens))
                            .font(TokenPilotDesign.Typography.summaryStage)
                            .tracking(-1.0)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        colorScheme == .dark ? Color.white.opacity(0.96) : palette.text(.primary),
                                        heroGlow
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }

                    Spacer(minLength: 0)

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(model.t("Est. cost"))
                            .font(TokenPilotDesign.Typography.micro)
                            .foregroundStyle(palette.text(.tertiary))
                            .lineLimit(1)

                        Text(model.formattedCost(metrics.estimatedCostUSD))
                            .font(TokenPilotDesign.Typography.metric)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(palette.text(.primary))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.04))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(palette.borderColor(), lineWidth: 0.75)
                    )
                }

                CockpitTokenCompositionBar(
                    inputTokens: metrics.inputTokens,
                    outputTokens: metrics.outputTokens,
                    cacheTokens: metrics.cacheTokens,
                    inputLabel: model.t("Input"),
                    outputLabel: model.t("Output"),
                    cacheLabel: model.t("Cache tokens")
                )

                CockpitTelemetryStrip(cells: [
                    CockpitTelemetryCell(
                        id: "requests",
                        label: model.t("Requests"),
                        value: "\(metrics.requestCount)"
                    ),
                    CockpitTelemetryCell(
                        id: "mostUsed",
                        label: model.t("Most used"),
                        value: metrics.mostUsedProvider.map { model.t($0.displayName) } ?? "—",
                        valueColor: metrics.mostUsedProvider.map { palette.accent(for: $0) }
                    ),
                    CockpitTelemetryCell(
                        id: "busiestHour",
                        label: model.t("Busiest hour"),
                        value: metrics.busiestHour.map { "\($0):00" } ?? "—"
                    )
                ], frameless: true)

                if let coverageStart = model.historyCoverageStart {
                    Label(
                        String(format: model.t("Stored history begins %@. Earlier activity is not in these totals."), coverageStart.formatted(.dateTime.month().day().hour().minute())),
                        systemImage: "clock.arrow.circlepath"
                    )
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(palette.text(.secondary))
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
