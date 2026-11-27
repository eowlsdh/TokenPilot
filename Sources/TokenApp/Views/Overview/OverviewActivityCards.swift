import SwiftUI
import TokenCore

struct ContextHealthCard: View {
    let assessments: [ContextHealthAssessment]
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Context health"), systemImage: "rectangle.compress.vertical")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Text(model.t("Local signals, not provider quota"))
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(palette.text(.tertiary))
                        .lineLimit(1)
                }

                ForEach(assessments) { assessment in
                    contextHealthRow(assessment)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.t("Context health"))
    }

    private func contextHealthRow(_ assessment: ContextHealthAssessment) -> some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
            HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.sm) {
                Text(model.providerDisplayName(assessment.provider))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    .foregroundStyle(palette.text(.primary))
                    .lineLimit(1)

                Spacer(minLength: 0)

                if let usedPercent = assessment.usedPercent {
                    Text("\(usedPercent)%")
                        .font(TokenPilotDesign.Typography.metricSmall)
                        .monospacedDigit()
                        .foregroundStyle(levelColor(assessment.level))
                        .lineLimit(1)
                }

                StatusBadge(label: levelText(assessment.level), color: levelColor(assessment.level))

                if assessment.isFillingFast {
                    Text(model.t("Filling fast"))
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(palette.status(.warning))
                        .lineLimit(1)
                }
            }

            if let usedPercent = assessment.usedPercent {
                CockpitSegmentedBar(
                    percent: usedPercent,
                    color: levelColor(assessment.level),
                    height: 4,
                    showThresholdTicks: false,
                    accessibilityLabel: model.providerDisplayName(assessment.provider),
                    accessibilityValue: "\(usedPercent)%"
                )
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(model.providerDisplayName(assessment.provider)), \(levelText(assessment.level)), \(usedPercentText(assessment))")
    }

    private func levelText(_ level: ContextHealthLevel) -> String {
        switch level {
        case .healthy: return model.t("Healthy")
        case .elevated: return model.t("Elevated")
        case .bloat: return model.t("Bloat")
        }
    }

    private func levelColor(_ level: ContextHealthLevel) -> Color {
        switch level {
        case .healthy: return palette.status(.calm)
        case .elevated: return palette.status(.warning)
        case .bloat: return palette.status(.danger)
        }
    }

    private func usedPercentText(_ assessment: ContextHealthAssessment) -> String {
        guard let usedPercent = assessment.usedPercent else { return model.t("No data") }
        return "\(usedPercent)%"
    }
}

struct UsageStreakCard: View {
    let streak: UsageStreak
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Activity streak"), systemImage: "flame.fill")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    StatusBadge(
                        label: "\(TokenPilotFormatters.compactNumber(streak.currentDays)) \(model.t("days"))",
                        color: palette.status(.calm)
                    )
                }

                Text(streakSummaryText)
                    .font(TokenPilotDesign.Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(palette.text(.secondary))
                    .lineLimit(1)

                Text(model.t("Local activity, not provider quota"))
                    .font(TokenPilotDesign.Typography.micro)
                    .foregroundStyle(palette.text(.tertiary))
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(model.t("Activity streak")): " +
            "\(TokenPilotFormatters.compactNumber(streak.currentDays)) \(model.t("days"))"
        )
    }

    private var streakSummaryText: String {
        String(
            format: model.t("Longest: %@ days"),
            TokenPilotFormatters.compactNumber(streak.longestDays)
        )
    }
}

struct ActivityMilestonesCard: View {
    let milestones: [ActivityMilestone]
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Milestones"), systemImage: "trophy.fill")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Text(model.t("Local activity, not provider quota"))
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(palette.text(.tertiary))
                        .lineLimit(1)
                }

                LazyVGrid(
                    columns: [
                        GridItem(.adaptive(minimum: 92), spacing: TokenPilotDesign.Spacing.sm)
                    ],
                    alignment: .leading,
                    spacing: TokenPilotDesign.Spacing.sm
                ) {
                    ForEach(milestones) { milestone in
                        milestoneChip(milestone)
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            "\(model.t("Milestones")): \(milestones.map { milestoneLabel($0) }.joined(separator: ", "))"
        )
    }

    private func milestoneChip(_ milestone: ActivityMilestone) -> some View {
        Text(milestoneLabel(milestone))
            .font(TokenPilotDesign.Typography.micro.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(palette.status(.calm))
            .padding(.horizontal, TokenPilotDesign.Spacing.sm)
            .padding(.vertical, TokenPilotDesign.Spacing.xs)
            .background(Capsule().fill(palette.status(.calm).opacity(0.12)))
    }

    private func milestoneLabel(_ milestone: ActivityMilestone) -> String {
        switch milestone.dimension {
        case .lifetimeTokens:
            return "\(TokenPilotFormatters.compactNumber(milestone.threshold)) \(model.t("tok"))"
        case .activeDays:
            return "\(milestone.threshold) \(model.t("active days"))"
        case .totalRequests:
            return "\(TokenPilotFormatters.compactNumber(milestone.threshold)) \(model.t("requests"))"
        case .longestStreak:
            return "\(milestone.threshold) \(model.t("day streak"))"
        }
    }
}

struct BudgetGuardrailCard: View {
    let budget: BudgetGuardrailSnapshot
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Budget guardrails"), systemImage: "creditcard.fill")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Text(model.t("Local activity, not provider quota"))
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(palette.text(.tertiary))
                        .lineLimit(1)
                }

                budgetLine(budget.daily, title: model.t("Today"), language: model.settings.localization.language)
                if let projection = model.budgetPaceProjection {
                    Text(
                        String(
                            format: model.t("At this pace, daily budget exhausts in ~%@ (est.)"),
                            TokenPilotFormatters.compactRemainingTime(until: projection.estimatedExhaustionAt, language: model.settings.localization.language)
                        )
                    )
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(projectionColor(projection))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                }
                if budget.weekly.budgetTokens > 0 {
                    budgetLine(budget.weekly, title: model.t("This week"), language: model.settings.localization.language)
                }
                if budget.monthly.budgetTokens > 0 {
                    budgetLine(budget.monthly, title: model.t("This month"), language: model.settings.localization.language)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            "\(model.t("Budget guardrails")): " +
            "\(TokenPilotFormatters.compactNumber(budget.daily.tokens)) / " +
            "\(TokenPilotFormatters.compactNumber(budget.daily.budgetTokens))"
        )
    }

    @ViewBuilder
    private func budgetLine(_ progress: BudgetGuardrailProgress, title: String, language: TokenPilotLanguage) -> some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.sm) {
                Text(title)
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(palette.text(.secondary))
                    .lineLimit(1)

                Spacer(minLength: 0)

                Text(
                    "\(TokenPilotFormatters.compactNumber(progress.tokens)) / " +
                    "\(TokenPilotFormatters.compactNumber(progress.budgetTokens)) " +
                    model.t("tok")
                )
                .font(TokenPilotDesign.Typography.metricSmall)
                .monospacedDigit()
                .foregroundStyle(budgetColor(progress))
                .lineLimit(1)
                .minimumScaleFactor(0.78)
            }

            CockpitSegmentedBar(
                percent: progress.percent,
                color: budgetColor(progress),
                height: 5,
                accessibilityLabel: title,
                accessibilityValue: "\(progress.percent)%"
            )
        }
    }

    private func budgetColor(_ progress: BudgetGuardrailProgress) -> Color {
        if progress.budgetTokens == 0 { return palette.text(.tertiary) }
        if progress.crossedThreshold {
            return palette.status(.danger)
        }
        if progress.percent >= 80 {
            return palette.status(.warning)
        }
        return palette.status(.trust)
    }

    private func projectionColor(_ projection: BudgetPaceProjection) -> Color {
        if projection.hoursUntilExhaustion < 2 {
            return palette.status(.danger)
        }
        if projection.hoursUntilExhaustion < 6 {
            return palette.status(.warning)
        }
        return palette.text(.secondary)
    }
}

struct AlertsStatusRow: View {
    let text: String
    var isSnoozed: Bool = false
    var resumeActionLabel: String = ""
    var snoozeActionLabel: String = ""
    var onResume: (() -> Void)? = nil
    var onSnooze: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        let bellColor = isSnoozed ? palette.status(.warning) : palette.status(.calm)
        GlassCard(
            padding: TokenPilotDesign.Spacing.md,
            surface: .cardMuted,
            cornerRadius: TokenPilotDesign.Radius.md
        ) {
            HStack(spacing: TokenPilotDesign.Spacing.md) {
                ZStack {
                    Circle()
                        .fill(bellColor.opacity(colorScheme == .dark ? 0.16 : 0.12))
                        .frame(width: 26, height: 26)
                    Image(systemName: isSnoozed ? "bell.slash.fill" : "bell.badge.fill")
                        .font(TokenPilotDesign.Typography.captionStrong)
                        .foregroundStyle(bellColor)
                }
                .accessibilityHidden(true)

                Text(text)
                    .font(TokenPilotDesign.Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(palette.text(.secondary))
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)

                Spacer(minLength: 0)

                if isSnoozed, let onResume {
                    CockpitActionButton(
                        title: resumeActionLabel,
                        isCompact: true,
                        action: onResume
                    )
                } else if !isSnoozed, let onSnooze, !snoozeActionLabel.isEmpty {
                    CockpitActionButton(
                        title: snoozeActionLabel,
                        systemImage: "moon.zzz",
                        isCompact: true,
                        action: onSnooze
                    )
                }
            }
        }
        .accessibilityElement(children: (isSnoozed || onSnooze != nil) ? .contain : .combine)
        .accessibilityLabel(text)
    }
}
