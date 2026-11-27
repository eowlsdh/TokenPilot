import SwiftUI
import StoreKit
import TokenCore

struct TokenPilotRootView: View {
    @ObservedObject var model: TokenPilotViewModel

    @State private var isRefreshHovered = false
    @Environment(\.requestReview) private var requestReview
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride

    private var reduceMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }

    var body: some View {
        VStack(spacing: TokenPilotDesign.Spacing.section) {
            header
            navigation

            if let message = model.bannerMessage {
                banner(message)
            }

            Group {
                switch model.selectedScreen {
                case .overview:
                    OverviewScreen(model: model)
                case .history:
                    HistoryScreen(model: model)
                case .settings:
                    SettingsScreen(model: model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .overlay { screenShortcutButtons }
        .environment(\.tokenPilotLanguage, model.settings.localization.language)
        .environment(\.tokenPilotPercentDisplay, model.settings.capacityPercentDisplay)
        .environment(\.locale, Locale(identifier: model.settings.localization.language.localeIdentifier ?? Locale.current.identifier))
        .padding(TokenPilotDesign.Spacing.xl)
        .frame(width: TokenPilotDesign.popoverWidth, height: TokenPilotDesign.popoverHeight)
        .foregroundStyle(TokenPilotDesign.text(.primary))
        .background(
            VisualEffectBackground(material: .sidebar, blendingMode: .behindWindow)
                .overlay(TokenPilotDesign.glassTint)
        )
        .onChange(of: model.shouldTriggerStoreReview) { _, shouldPrompt in
            guard shouldPrompt else { return }
            model.consumeStoreReviewPrompt()
            requestReview()
        }
    }

    /// Invisible keyboard shortcuts for screen switching (⌘1 Overview, ⌘2 History, ⌘3 Settings).
    /// Mirrors TokenBar's ⌘N tab navigation while keeping the segmented picker as the visual control.
    private var screenShortcutButtons: some View {
        ZStack {
            Button(action: { model.selectedScreen = .overview }) { EmptyView() }
                .keyboardShortcut("1", modifiers: .command)
                .accessibilityHidden(true)
            Button(action: { model.selectedScreen = .history }) { EmptyView() }
                .keyboardShortcut("2", modifiers: .command)
                .accessibilityHidden(true)
            Button(action: { model.selectedScreen = .settings }) { EmptyView() }
                .keyboardShortcut("3", modifiers: .command)
                .accessibilityHidden(true)
            Button(action: { model.onOpenSettingsWindow?() }) { EmptyView() }
                .keyboardShortcut(",", modifiers: .command)
                .accessibilityHidden(true)
        }
        .frame(width: 0, height: 0)
        .hidden()
    }

    private var header: some View {
        HStack(spacing: TokenPilotDesign.Spacing.md) {
            TokenPilotBrandMark()
                .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xxs) {
                Text(model.t("TokenPilot"))
                    .font(TokenPilotDesign.Typography.appTitle)
                    .foregroundStyle(TokenPilotDesign.text(.primary))
                    .lineLimit(1)

                Text(model.menuBarTitle)
                    .font(TokenPilotDesign.Typography.micro)
                    .monospacedDigit()
                    .foregroundStyle(TokenPilotDesign.text(.secondary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
                    .help(model.menuBarAccessibilityLabel)
                    .accessibilityLabel(model.menuBarAccessibilityLabel)

                if let lastUpdated = model.lastUpdatedText {
                    Text(lastUpdated)
                        .font(TokenPilotDesign.Typography.micro)
                        .monospacedDigit()
                        .foregroundStyle(TokenPilotDesign.text(.tertiary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.70)
                        .help(model.t("Last updated"))
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)

            headerModeIndicator

            pinButton

            refreshButton
        }
        // A minimum, not a fixed height: title plus two micro lines is about 47 pt, and a fixed
        // 40 pushed the last-updated line into the screen tabs below.
        .frame(minHeight: 40)
    }

    private var headerModeIndicator: some View {
        HStack(spacing: TokenPilotDesign.Spacing.xs) {
            Circle()
                .fill(TokenPilotDesign.status(model.dataSourceMode.headerStatusRole))
                .frame(width: 5, height: 5)
                .accessibilityHidden(true)

            Text(model.t(model.dataSourceMode.displayLabel))
                .font(TokenPilotDesign.Typography.micro)
                .foregroundStyle(TokenPilotDesign.text(.secondary))
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(model.t(model.dataSourceMode.displayLabel))
        .help(model.t(model.dataSourceMode.displayLabel))
    }

    private var navigation: some View {
        Picker(model.t("Screen"), selection: $model.selectedScreen) {
            ForEach(TokenPilotViewModel.Screen.allCases) { screen in
                Text(model.t(screen.rawValue)).tag(screen)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(height: 30)
        .accessibilityLabel(model.t("Screen"))
        .help(model.t("Switch screens with ⌘1, ⌘2, ⌘3"))
        .focusable()
    }

    private var pinButton: some View {
        Button {
            model.isPopoverPinned.toggle()
        } label: {
            Image(systemName: model.isPopoverPinned ? "pin.fill" : "pin")
                .font(TokenPilotDesign.Typography.glyph)
                .frame(width: 30, height: 30)
                .glassSurface(
                    cornerRadius: TokenPilotDesign.Radius.sm,
                    surface: model.isPopoverPinned ? .cardElevated : .chip
                )
        }
        .buttonStyle(.plain)
        .foregroundStyle(model.isPopoverPinned ? TokenPilotDesign.status(.trust) : TokenPilotDesign.text(.secondary))
        .accessibilityLabel(model.t(model.isPopoverPinned ? "Unpin popover" : "Pin popover"))
        .help(model.t(model.isPopoverPinned ? "Unpin popover" : "Pin popover"))
        .focusable()
    }

    private var refreshButton: some View {
        Button {
            Task { await model.refresh() }
        } label: {
            Group {
                if model.isRefreshing {
                    ProgressView()
                        .controlSize(.mini)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .font(TokenPilotDesign.Typography.glyph)
                        .rotationEffect(.degrees(refreshArrowRotation))
                }
            }
            .frame(width: 30, height: 30)
            .glassSurface(cornerRadius: TokenPilotDesign.Radius.sm, surface: .chip)
        }
        .buttonStyle(.plain)
        .foregroundStyle(TokenPilotDesign.text(.secondary))
        .onHover { hovering in
            if reduceMotion {
                isRefreshHovered = hovering
            } else {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.7)) {
                    isRefreshHovered = hovering
                }
            }
        }
        .disabled(model.isRefreshing)
        .keyboardShortcut("r", modifiers: [.command])
        .accessibilityLabel(model.t("Refresh"))
        .accessibilityValue(model.isRefreshing ? model.t("Refreshing") : model.t("Ready"))
        .help(model.t("Refresh"))
        .focusable()
    }

    private var refreshArrowRotation: Double {
        isRefreshHovered ? 50 : 0
    }

    /// VoiceOver hears which kind of message it is, not only its words.
    private func announcement(_ message: String) -> String {
        model.bannerIsProblem ? "\(model.t("Problem")): \(message)" : message
    }

    private func banner(_ message: String) -> some View {
        GlassCard(
            padding: TokenPilotDesign.Spacing.lg,
            surface: .cardMuted,
            cornerRadius: TokenPilotDesign.Radius.md
        ) {
            HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                // A problem gets the warning glyph and colour; a confirmation stays quiet. Shape and
                // colour both change, so neither alone carries the difference.
                Image(systemName: model.bannerIsProblem ? "exclamationmark.triangle.fill" : "info.circle")
                    .font(TokenPilotDesign.Typography.captionStrong)
                    .foregroundStyle(model.bannerIsProblem ? TokenPilotDesign.status(.warning) : TokenPilotDesign.text(.secondary))
                    .accessibilityHidden(true)

                Text(message)
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(model.bannerIsProblem ? TokenPilotDesign.text(.primary) : TokenPilotDesign.text(.secondary))
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)

                Button(model.t("Dismiss")) { model.bannerMessage = nil }
                    .buttonStyle(.plain)
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.text(.secondary))
                    .focusable()
            }
        }
        // The banner is the app's only answer to "did that work?", and it appears at the top of the
        // popover — often hundreds of points away from the button that was just pressed, outside
        // that screen's ScrollView. A VoiceOver user pressing Save with an empty field kept focus
        // on the button and heard nothing at all. Speaking it is the whole fix.
        .accessibilityAddTraits(.updatesFrequently)
        .onChange(of: message) { _, newMessage in
            AccessibilityNotification.Announcement(announcement(newMessage)).post()
        }
        .onAppear { AccessibilityNotification.Announcement(announcement(message)).post() }
    }
}

private extension TokenPilotViewModel.DataSourceMode {
    var headerStatusRole: TokenPilotDesign.StatusRole {
        switch self {
        case .live:
            return .trust
        case .experimental, .compatibilityBridge:
            return .warning
        case .local, .manual, .stale, .mock, .disconnected:
            return .neutral
        }
    }
}

struct OverviewScreen: View {
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.section) {
                // Capacity first: when no source is connected yet, guide setup calmly instead of
                // greeting new users with an error wall.
                if hasNoOverviewData {
                    WelcomeOnboardingCard(model: model)
                } else {
                    UsageSummaryCard(model: model)

                    if shouldShowProviderOverviewList {
                        ProviderOverviewList(
                            snapshots: model.overviewSnapshots,
                            assessments: model.capacityAssessments,
                            presentations: model.capacityPresentations,
                            errors: model.capacityRefreshErrors,
                            runtimeRecoveryRequired: model.capacityRuntimeRecoveryRequired,
                            selectedHeroProvider: model.selectedOverviewHeroProvider,
                            openDiagnostics: { model.openProviderDiagnostics() },
                            refreshProviders: { Task { await model.refresh() } },
                            onSelectProvider: { model.toggleOverviewHeroProvider($0) }
                        )
                    } else if model.overviewSnapshots.isEmpty && model.capacityPresentations.isEmpty {
                        emptyOverviewState
                    }
                }

                if activityCardCount > 0 {
                    CollapsibleSection(
                        title: model.t("Activity"),
                        subtitle: model.t("Local activity, not provider quota"),
                        systemImage: "chart.bar.doc.horizontal",
                        badge: "\(activityCardCount)"
                    ) {
                        if model.usageStreak.hasActivity {
                            UsageStreakCard(streak: model.usageStreak, model: model)
                        }
                        if !model.activityMilestones.isEmpty {
                            ActivityMilestonesCard(milestones: model.activityMilestones, model: model)
                        }
                        if model.budgetGuardrails.hasAnyBudget {
                            BudgetGuardrailCard(budget: model.budgetGuardrails, model: model)
                        }
                        if !model.contextHealthAssessments.isEmpty {
                            ContextHealthCard(assessments: model.contextHealthAssessments, model: model)
                        }
                    }
                }

                AlertsStatusRow(
                    text: model.alertsSnoozeUntilText ?? model.alertStatusText,
                    isSnoozed: model.isAlertsSnoozed,
                    resumeActionLabel: model.t("Resume alerts"),
                    onResume: { model.resumeAlerts() }
                )
            }
            .padding(.bottom, TokenPilotDesign.Spacing.section)
        }
    }

    private var activityCardCount: Int {
        var count = 0
        if model.usageStreak.hasActivity { count += 1 }
        if !model.activityMilestones.isEmpty { count += 1 }
        if model.budgetGuardrails.hasAnyBudget { count += 1 }
        if !model.contextHealthAssessments.isEmpty { count += 1 }
        return count
    }

    private var hasNoOverviewData: Bool {
        model.overviewSnapshots.isEmpty &&
            model.capacityPresentations.isEmpty &&
            model.capacityRefreshErrors.isEmpty &&
            !model.capacityRuntimeRecoveryRequired
    }

    private var shouldShowProviderOverviewList: Bool {
        if model.capacityRuntimeRecoveryRequired || !model.capacityRefreshErrors.isEmpty {
            return true
        }
        var providers: Set<Provider> = Set(model.overviewSnapshots.map(\.provider))
        for assessment in model.capacityAssessments {
            providers.insert(assessment.observation.seriesID.provider)
        }
        if providers.count > 1 { return true }
        if providers.count == 1, let onlyProvider = providers.first {
            let count = model.capacityAssessments.filter { $0.observation.seriesID.provider == onlyProvider }.count
            return count > 1
        }
        return false
    }

    private var emptyOverviewState: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
            EmptyStateCard(
                icon: "tray",
                title: model.t("No data"),
                message: model.t("Run Auto-detect or Provider Diagnostics to recover source health.")
            )
            Button(model.t("Open Settings")) {
                model.selectedScreen = .settings
            }
            .tokenPilotProminentGlassButton(tint: TokenPilotDesign.status(.goal))
            .focusable()
        }
    }
}

struct WelcomeOnboardingCard: View {
    @ObservedObject var model: TokenPilotViewModel

    private let primaryOnboardingProviders: [Provider] = [.claude, .codex, .gemini, .opencode]

    var body: some View {
        GlassCard(surface: .cardElevated) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.md) {
                    TokenPilotBrandMark()
                        .frame(width: 28, height: 28)

                    VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                        Text(model.t("Connect your AI coding assistants"))
                            .font(TokenPilotDesign.Typography.cardTitle)
                            .foregroundStyle(TokenPilotDesign.text(.primary))

                        Text(model.t("Pick the tools you use, then detect local usage metadata in one click. No account, no cookies, no telemetry."))
                            .font(TokenPilotDesign.Typography.explanation)
                            .foregroundStyle(TokenPilotDesign.text(.secondary))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                TokenPilotSeparator()

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                    Text(model.t("1. Choose your tools"))
                        .font(TokenPilotDesign.Typography.captionStrong)
                        .foregroundStyle(TokenPilotDesign.text(.secondary))

                    LazyVGrid(
                        columns: [GridItem(.flexible()), GridItem(.flexible())],
                        spacing: TokenPilotDesign.Spacing.sm
                    ) {
                        ForEach(primaryOnboardingProviders) { provider in
                            onboardingProviderToggle(provider)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                    Text(model.t("2. Connect local sources"))
                        .font(TokenPilotDesign.Typography.captionStrong)
                        .foregroundStyle(TokenPilotDesign.text(.secondary))

                    HStack(spacing: TokenPilotDesign.Spacing.md) {
                        Button(model.t("Auto-detect sources")) {
                            Task { await model.checkAllConnections() }
                        }
                        .tokenPilotProminentGlassButton(tint: TokenPilotDesign.calm)
                        .focusable()

                        Button(model.t("Open Settings")) {
                            model.selectedScreen = .settings
                        }
                        .tokenPilotGlassButton()
                        .focusable()
                    }

                    Button {
                        model.settings.showMockDataWhenDisconnected = true
                    } label: {
                        Text(model.t("Try sample preview"))
                            .font(TokenPilotDesign.Typography.caption)
                            .foregroundStyle(TokenPilotDesign.status(.goal))
                            .padding(.vertical, TokenPilotDesign.Spacing.xxs)
                    }
                    .buttonStyle(.plain)
                    .focusable()
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.t("Connect your AI coding assistants"))
    }

    private func onboardingProviderToggle(_ provider: Provider) -> some View {
        let isOn = model.isProviderEnabled(provider)
        return Toggle(
            isOn: Binding(
                get: { model.isProviderEnabled(provider) },
                set: { model.setProvider(provider, isEnabled: $0) }
            )
        ) {
            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                ProviderSignatureMark(provider: provider, size: 16)
                    .saturation(isOn ? 1 : 0)
                    .opacity(isOn ? 1 : 0.45)
                Text(model.providerDisplayName(provider))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(isOn ? TokenPilotDesign.calm : TokenPilotDesign.text(.tertiary))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.button)
        .tokenPilotGlassButton()
        .foregroundStyle(isOn ? TokenPilotDesign.text(.primary) : TokenPilotDesign.text(.secondary))
        .frame(maxWidth: .infinity)
    }
}

struct ContextHealthCard: View {
    let assessments: [ContextHealthAssessment]
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Context health"), systemImage: "rectangle.compress.vertical")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Text(model.t("Local signals, not provider quota"))
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(TokenPilotDesign.textTertiary)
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
        HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.sm) {
            Text(model.providerDisplayName(assessment.provider))
                .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                .lineLimit(1)

            Spacer(minLength: 0)

            if let usedPercent = assessment.usedPercent {
                Text("\(usedPercent)%")
                    .font(TokenPilotDesign.Typography.metricSmall)
                    .monospacedDigit()
                    .foregroundStyle(levelColor(assessment.level))
                    .lineLimit(1)
            }

            Text(levelText(assessment.level))
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(levelColor(assessment.level))
                .lineLimit(1)

            if assessment.isFillingFast {
                Text(model.t("Filling fast"))
                    .font(TokenPilotDesign.Typography.micro)
                    .foregroundStyle(TokenPilotDesign.status(.warning))
                    .lineLimit(1)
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
        case .healthy: return TokenPilotDesign.calm
        case .elevated: return TokenPilotDesign.status(.warning)
        case .bloat: return TokenPilotDesign.status(.danger)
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

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Activity streak"), systemImage: "flame.fill")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Text("\(TokenPilotFormatters.compactNumber(streak.currentDays)) \(model.t("days"))")
                        .font(TokenPilotDesign.Typography.metricCompact)
                        .monospacedDigit()
                        .foregroundStyle(TokenPilotDesign.calm)
                        .lineLimit(1)
                }

                Text(streakSummaryText)
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .lineLimit(1)

                Text(model.t("Local activity, not provider quota"))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textTertiary)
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

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Milestones"), systemImage: "trophy.fill")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Text(model.t("Local activity, not provider quota"))
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(TokenPilotDesign.textTertiary)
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
            .foregroundStyle(TokenPilotDesign.calm)
            .padding(.horizontal, TokenPilotDesign.Spacing.sm)
            .padding(.vertical, TokenPilotDesign.Spacing.xs)
            .background(Capsule().fill(TokenPilotDesign.calm.opacity(0.12)))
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

    var body: some View {
        GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    Label(model.t("Budget guardrails"), systemImage: "creditcard.fill")
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    Text(model.t("Local activity, not provider quota"))
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(TokenPilotDesign.textTertiary)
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
                    .foregroundStyle(TokenPilotDesign.textSecondary)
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

            ProgressLine(
                percent: progress.percent,
                color: budgetColor(progress),
                accessibilityLabel: title,
                accessibilityValue: "\(progress.percent)%"
            )
        }
    }

    private func budgetColor(_ progress: BudgetGuardrailProgress) -> Color {
        if progress.budgetTokens == 0 { return TokenPilotDesign.text(.tertiary) }
        if progress.crossedThreshold {
            return TokenPilotDesign.status(.danger)
        }
        if progress.percent >= 80 {
            return TokenPilotDesign.status(.warning)
        }
        return TokenPilotDesign.trust
    }

    private func projectionColor(_ projection: BudgetPaceProjection) -> Color {
        if projection.hoursUntilExhaustion < 2 {
            return TokenPilotDesign.status(.danger)
        }
        if projection.hoursUntilExhaustion < 6 {
            return TokenPilotDesign.status(.warning)
        }
        return TokenPilotDesign.text(.secondary)
    }
}

struct CapacityDisplayItem: Identifiable {
    let assessment: CapacityAssessment
    let presentation: CapacityPresentation
    var percentDisplay: CapacityPercentDisplay = .remaining

    var id: String { assessment.transitionKey }
    var provider: Provider { assessment.observation.seriesID.provider }
    var valueKind: CapacityUnit { assessment.observation.value.kind }
    var remainingPercent: Int? { Int(presentation.data["remainingPercent"] ?? "") }
    var usedPercent: Int? { Int(presentation.data["usedPercent"] ?? "") }
    var count: Int? { Int(presentation.data["count"] ?? "") }
    var tokens: Int? { Int(presentation.data["tokens"] ?? "") }
    var resetAt: Date? { assessment.observation.resetAt }
    var observedAt: Date { assessment.observation.observedAt }

    /// The percentage as the user chose to read it. Risk colour and ordering keep using remaining.
    var shownPercent: Int? {
        remainingPercent.map { percentDisplay.shown(remaining: $0, used: usedPercent) }
    }

    var progressPercent: Int? {
        valueKind == .percent ? shownPercent : nil
    }

    var paceProjection: CapacityPaceProjection? {
        CapacityPaceService().projection(observation: assessment.observation)
    }

    var paceZone: CapacityPacingZoneAssessment? {
        CapacityPaceService().pacingZone(observation: assessment.observation)
    }

    func paceText(language: TokenPilotLanguage) -> String {
        guard let projection = paceProjection else { return "" }
        let zonePrefix: String
        if let zone = paceZone?.zone {
            zonePrefix = localized(zoneLabel(zone), language: language) + " · "
        } else {
            zonePrefix = ""
        }
        return zonePrefix + String(
            format: localized("At this pace, exhausts in ~%@ (est.)", language: language),
            TokenPilotFormatters.compactRemainingTime(until: projection.estimatedExhaustionAt, language: language)
        )
    }

    var paceZoneColor: Color {
        switch paceZone?.zone {
        case .hot:
            return TokenPilotDesign.status(.danger)
        case .steady:
            return TokenPilotDesign.status(.warning)
        case .safe, nil:
            return TokenPilotDesign.status(.calm)
        }
    }

    private func zoneLabel(_ zone: CapacityPacingZone) -> String {
        switch zone {
        case .safe: return "Safe pace"
        case .steady: return "Steady pace"
        case .hot: return "Hot pace"
        }
    }

    var progressColor: Color {
        TokenPilotDesign.quotaRiskColor(assessment.risk, eligibility: assessment.alertEligibility)
    }
    var statusColor: Color {
        switch assessment.risk {
        case .critical:
            return TokenPilotDesign.status(.danger)
        case .warning:
            return TokenPilotDesign.status(.warning)
        case .normal:
            return assessment.alertEligibility == .percent ? TokenPilotDesign.status(.calm) : TokenPilotDesign.text(.secondary)
        case .informational:
            return TokenPilotDesign.text(.secondary)
        case .stale:
            return TokenPilotDesign.status(.warning)
        case .unavailable:
            return TokenPilotDesign.text(.tertiary)
        }
    }

    var valueColor: Color {
        valueKind == .percent ? progressColor : TokenPilotDesign.text(.primary)
    }



    func title(language: TokenPilotLanguage) -> String {
        "\(localized(provider.displayName, language: language)) · \(seriesLabel(language: language))"
    }

    func seriesLabel(language: TokenPilotLanguage) -> String {
        let series = assessment.observation.seriesID
        switch series.unit {
        case .percent:
            if let duration = series.durationMinutes {
                return durationLabel(duration, language: language)
            }
            switch series.providerWindowID {
            case "five-hour": return localized("5h", language: language)
            case "seven-day": return localized("Week", language: language)
            default: return localized("Limit", language: language)
            }
        case .currency:
            return localized("Balance", language: language)
        case .requestCount:
            return localized("Requests", language: language)
        case .tokens:
            return localized("Context", language: language)
        case .credits:
            return localized("Credits", language: language)
        }
    }

    func primaryValue(language: TokenPilotLanguage) -> String {
        switch valueKind {
        case .percent:
            // Said in words: a bare "85%" did not say whether it was what is left or what is used,
            // and provider usage pages count the other way.
            guard let shownPercent else { return "—" }
            let format = percentDisplay == .used ? "%d%% used" : "%d%% left"
            return String(format: localized(format, language: language), shownPercent)
        case .currency:
            guard let amount = presentation.data["amount"],
                  let currency = presentation.data["currency"] else {
                return "—"
            }
            return formattedMoney(amount: amount, currency: currency)
        case .requestCount:
            guard let count else { return "—" }
            return "\(TokenPilotFormatters.compactNumber(count)) \(localized("Requests", language: language))"
        case .tokens:
            guard let tokens else { return "—" }
            return "\(TokenPilotFormatters.compactNumber(tokens)) \(localized("tok", language: language))"
        case .credits:
            guard let credits = presentation.data["credits"] else { return "—" }
            return "\(TokenPilotFormatters.creditAmount(credits)) \(localized("credits", language: language))"
        }
    }

    func statusLabel(language: TokenPilotLanguage) -> String {
        if assessment.alertEligibility == .percent {
            switch assessment.risk {
            case .critical: return localized("Critical", language: language)
            case .warning: return localized("Warning", language: language)
            case .normal: return localized("Stable", language: language)
            case .informational: return localized("Informational", language: language)
            case .stale: return localized("Stale", language: language)
            case .unavailable: return localized("Unavailable", language: language)
            }
        }
        return provenanceLabel(language: language)
    }

    func freshnessLabel(language: TokenPilotLanguage) -> String {
        switch assessment.freshness {
        case .fresh: return localized("Fresh", language: language)
        case .stale: return localized("Stale", language: language)
        case .unavailable: return localized("Unavailable", language: language)
        }
    }

    func provenanceLabel(language: TokenPilotLanguage) -> String {
        switch assessment.eligibilityReason {
        case .eligible:
            return localized("Provider reported", language: language)
        case .unsupportedSource:
            switch assessment.observation.stability {
            case .compatibilityBridge:
                return localized("Bridge", language: language)
            case .experimentalTransport:
                return localized("Experimental", language: language)
            case .manual:
                return localized("Manual source", language: language)
            case .unavailable:
                return localized("Unavailable", language: language)
            case .supported:
                return localized("Unsupported source", language: language)
            }
        case .manualSource:
            return localized("Manual source", language: language)
        case .staleEvidence:
            return localized("Stale evidence", language: language)
        case .activityOnly:
            return localized("Activity only", language: language)
        case .invalidEvidence:
            return localized("Unavailable", language: language)
        case .pendingBalanceBinding:
            return localized("Pending balance", language: language)
        }
    }


    func authorityLabel(language: TokenPilotLanguage) -> String {
        switch presentation.data["authority"] {
        case "providerReported": return localized("Provider reported", language: language)
        case "localDerived": return localized("Local derived", language: language)
        case "userEntered": return localized("User entered", language: language)
        case "synthetic": return localized("Synthetic", language: language)
        default: return localized("Unavailable", language: language)
        }
    }

    func stabilityLabel(language: TokenPilotLanguage) -> String {
        switch presentation.data["stability"] {
        case "supported": return localized("Supported", language: language)
        case "compatibilityBridge": return localized("Compatibility bridge", language: language)
        case "experimentalTransport": return localized("Experimental connector", language: language)
        case "manual": return localized("Manual entry", language: language)
        default: return localized("Unavailable", language: language)
        }
    }

    func actionLabel(language: TokenPilotLanguage) -> String {
        switch assessment.actionKey {
        case .waitForReset: return localized("Wait for reset", language: language)
        case .refreshProvider: return localized("Refresh provider", language: language)
        case .reviewSource: return localized("Review source", language: language)
        case .reviewExperimentalConnector: return localized("Review experimental connector", language: language)
        case .enterManualValue: return localized("Enter manual value", language: language)
        case .reviewBalance: return localized("Review balance", language: language)
        case .openProviderDiagnostics: return localized("Open Provider Diagnostics", language: language)
        }
    }

    func guidanceLabel(language: TokenPilotLanguage) -> String {
        "\(localized("Next action", language: language)): \(actionLabel(language: language))"
    }


    func resetText(language: TokenPilotLanguage) -> String {
        guard let resetAt else { return localized("No reset", language: language) }
        // From now, like the live countdown beside it. Measured from when the value was read, the
        // same card showed "리셋 56분" above "리셋까지 51분 58초", and the gap grew as the reading aged.
        return "\(localized("Reset", language: language)) \(TokenPilotFormatters.remainingTime(until: resetAt, language: language))"
    }

    func observedText(language: TokenPilotLanguage) -> String {
        "\(localized("Last updated", language: language)) \(TokenPilotFormatters.clock(assessment.observation.observedAt, language: language))"
    }

    func truthSummary(language: TokenPilotLanguage) -> String {
        [
            authorityLabel(language: language),
            stabilityLabel(language: language),
            freshnessLabel(language: language)
        ].joined(separator: " · ")
    }

    func metadataSummary(language: TokenPilotLanguage) -> String {
        [
            resetText(language: language),
            observedText(language: language)
        ].joined(separator: " · ")
    }

    var showsRiskStatusBadge: Bool {
        assessment.alertEligibility == .percent
    }

    func progressAccessibilityValue(language: TokenPilotLanguage) -> String {
        if let remainingPercent, let usedPercent {
            return "\(localized("Remaining", language: language)) \(remainingPercent)%, \(localized("Used", language: language)) \(usedPercent)%"
        }
        if let remainingPercent {
            return "\(localized("Remaining", language: language)) \(remainingPercent)%"
        }
        return localized("Unavailable", language: language)
    }

    private func durationLabel(_ minutes: Int, language: TokenPilotLanguage) -> String {
        if minutes == 300 { return localized("5h", language: language) }
        if minutes == 10_080 { return localized("Week", language: language) }
        if minutes < 60 { return "\(minutes)m" }
        if minutes < 1_440, minutes % 60 == 0 { return "\(minutes / 60)h" }
        if minutes % 1_440 == 0 { return "\(minutes / 1_440)d" }
        return "\(minutes)min"
    }

    private func formattedMoney(amount: String, currency: String) -> String {
        guard let decimal = Decimal(string: amount) else {
            return "\(currency.uppercased()) \(amount)"
        }
        let value = NSDecimalNumber(decimal: decimal).doubleValue
        if currency.uppercased() == "USD" {
            return String(format: "$%.2f", value)
        }
        return "\(currency.uppercased()) \(String(format: "%.2f", value))"
    }
}

private func capacityDisplayItems(
    assessments: [CapacityAssessment],
    presentations: [CapacityPresentation],
    percentDisplay: CapacityPercentDisplay
) -> [CapacityDisplayItem] {
    Array(zip(assessments, presentations)).map {
        CapacityDisplayItem(assessment: $0.0, presentation: $0.1, percentDisplay: percentDisplay)
    }
}

private func capacityDisplayRank(_ item: CapacityDisplayItem) -> Int {
    let eligibilityRank: Int
    switch item.assessment.alertEligibility {
    case .percent: eligibilityRank = 100
    case .balance: eligibilityRank = 70
    case .ineligible: eligibilityRank = 20
    }

    let riskRank: Int
    switch item.assessment.risk {
    case .critical: riskRank = 60
    case .warning: riskRank = 50
    case .normal: riskRank = 40
    case .informational: riskRank = 30
    case .stale: riskRank = 10
    case .unavailable: riskRank = 0
    }

    return eligibilityRank + riskRank
}

struct UsageSummaryCard: View {
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.tokenPilotPercentDisplay) private var percentDisplay
    @ObservedObject var model: TokenPilotViewModel
    var body: some View {
        if let primaryItem {
            primaryContent(for: primaryItem)
        } else {
            unavailableContent
        }
    }

    private var items: [CapacityDisplayItem] {
        capacityDisplayItems(
            assessments: model.capacityAssessments,
            presentations: model.capacityPresentations,
            percentDisplay: percentDisplay
        )
    }

    private var primaryItem: CapacityDisplayItem? {
        if let selected = model.selectedOverviewHeroProvider,
           let matched = items
            .sorted(by: { capacityDisplayRank($0) > capacityDisplayRank($1) })
            .first(where: { $0.provider == selected }) {
            return matched
        }
        return items.sorted { capacityDisplayRank($0) > capacityDisplayRank($1) }.first
    }

    private func primaryContent(for item: CapacityDisplayItem) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.sm) {
                    ProviderSignatureMark(provider: item.provider, size: 22)

                    Text(item.title(language: language))
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(TokenPilotDesign.text(.primary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)

                    Spacer(minLength: 0)

                    if model.selectedOverviewHeroProvider != nil {
                        Button {
                            model.selectedOverviewHeroProvider = nil
                        } label: {
                            Text(localized("Auto", language: language))
                                .font(TokenPilotDesign.Typography.micro)
                        }
                        .tokenPilotGlassButton()
                        .controlSize(.mini)
                    }

                    SemanticChip(
                        label: item.provenanceLabel(language: language),
                        role: .truth
                    )
                    .help(item.truthSummary(language: language))

                    if item.showsRiskStatusBadge {
                        StatusBadge(label: item.statusLabel(language: language), color: item.statusColor)
                    }
                }

                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    MetricValueText(
                        value: item.primaryValue(language: language),
                        figureFont: TokenPilotDesign.Typography.metricLarge,
                        wordFont: TokenPilotDesign.Typography.metricLargeUnit
                    )
                    .monospacedDigit()
                    .foregroundStyle(item.valueColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)

                    Spacer(minLength: 0)

                    if let resetAt = item.resetAt, resetAt > Date() {
                        HStack(spacing: TokenPilotDesign.Spacing.xs) {
                            Image(systemName: "clock")
                                .font(TokenPilotDesign.Typography.chipGlyph)
                                .accessibilityHidden(true)
                            Text(localized("Reset in", language: language))
                            LiveResetCountdown(resetAt: resetAt)
                        }
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(TokenPilotDesign.text(.secondary))
                        .padding(.horizontal, TokenPilotDesign.Spacing.sm)
                        .padding(.vertical, TokenPilotDesign.Spacing.xs)
                        .background(TokenPilotDesign.surface(.chip), in: Capsule())
                        .help(item.resetText(language: language))
                    }
                }

                if let progressPercent = item.progressPercent {
                    ProgressLine(
                        percent: progressPercent,
                        color: item.progressColor,
                        accessibilityLabel: localized("Limit percent", language: language),
                        accessibilityValue: item.progressAccessibilityValue(language: language)
                    )
                }

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                    if item.assessment.actionKey != .waitForReset {
                        compactSummaryLine(item.guidanceLabel(language: language), color: TokenPilotDesign.text(.secondary))
                    }
                    let paceText = item.paceText(language: language)
                    if !paceText.isEmpty {
                        compactSummaryLine(paceText, color: item.paceZoneColor)
                    }
                    if let todayUsageSummaryText {
                        compactSummaryLine(todayUsageSummaryText, color: TokenPilotDesign.text(.secondary))
                    }
                    let throughput = model.throughputReading
                    if throughput.hasActivity {
                        compactSummaryLine(throughputText(throughput), color: TokenPilotDesign.text(.secondary))
                    }
                    if let recommendation = model.smartPilotRecommendation(for: item.assessment) {
                        HStack(spacing: TokenPilotDesign.Spacing.xs) {
                            Image(systemName: "sparkles")
                                .font(TokenPilotDesign.Typography.micro)
                                .accessibilityHidden(true)
                            Text(
                                String(
                                    format: localized("Most headroom right now: %@ (%d%% left)", language: language),
                                    localized(recommendation.recommendedProvider.displayName, language: language),
                                    recommendation.remainingPercent
                                )
                            )
                            .lineLimit(1)
                            .minimumScaleFactor(0.74)
                        }
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(TokenPilotDesign.status(.calm))
                    }
                }

                HStack(spacing: TokenPilotDesign.Spacing.sm) {
                    if item.resetAt == nil || (item.resetAt ?? .distantPast) <= Date() {
                        metadataLine(item.resetText(language: language))
                    }
                    metadataLine(item.observedText(language: language))
                }

                if let error = model.capacityRefreshErrors.first {
                    CapacityErrorInline(error: error)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel(for: item))
    }

    private var todayUsageSummaryText: String? {
        let metrics = model.overviewUsage.metrics
        guard metrics.totalTokens > 0 else { return nil }
        var parts = [
            "\(localized("Today's local usage", language: language)): \(TokenPilotFormatters.compactNumber(metrics.totalTokens)) \(localized("tok", language: language))"
        ]
        if metrics.estimatedCostUSD > 0 {
            parts.append("\(model.formattedCost(metrics.estimatedCostUSD)) \(localized("est.", language: language))")
        }
        return parts.joined(separator: " · ")
    }

    private func throughputText(_ reading: ThroughputReading) -> String {
        let perMinute: String
        if reading.tokensPerMinute >= 1_000 {
            perMinute = "\(Int(reading.tokensPerMinute / 1_000))K"
        } else if reading.tokensPerMinute >= 1 {
            perMinute = String(format: "%.1f", reading.tokensPerMinute)
        } else {
            perMinute = "<1"
        }
        return String(
            format: localized("~%@ tok/min over the last %d min (est.)", language: language),
            perMinute,
            reading.windowMinutes
        )
    }

    private var unavailableContent: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                capacityHeader(
                    value: "—",
                    detail: localized("Capacity unavailable", language: language),
                    valueColor: TokenPilotDesign.text(.secondary),
                    statusLabel: unavailableStatus,
                    statusColor: unavailableStatusColor
                )

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                    compactSummaryLine(unavailableDetail, color: TokenPilotDesign.text(.secondary))
                    compactSummaryLine(unavailableGuidance, color: TokenPilotDesign.text(.secondary))
                }

                metadataLine(unavailableMetadataSummary)

                if let error = model.capacityRefreshErrors.first {
                    CapacityErrorInline(error: error)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(localized("Capacity unavailable", language: language)), \(unavailableStatus), \(unavailableDetail), \(unavailableGuidance)")
    }

    private func capacityHeader(value: String, detail: String, valueColor: Color, statusLabel: String?, statusColor: Color) -> some View {
        HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.md) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                MetricValueText(value: value, figureFont: TokenPilotDesign.Typography.metricLarge, wordFont: TokenPilotDesign.Typography.metricLargeUnit)
                    .monospacedDigit()
                    .foregroundStyle(valueColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)

                Text(detail)
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.text(.secondary))
                    .lineLimit(2)
            }

            Spacer(minLength: 0)

            if let statusLabel, !statusLabel.isEmpty {
                StatusBadge(label: statusLabel, color: statusColor)
            }
        }
    }

    @ViewBuilder
    private func compactSummaryLine(_ text: String, color: Color) -> some View {
        if !text.isEmpty {
            Text(text)
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.74)
        }
    }

    private func metadataLine(_ text: String) -> some View {
        Text(text)
            .font(TokenPilotDesign.Typography.micro)
            .foregroundStyle(TokenPilotDesign.text(.tertiary))
            .lineLimit(1)
            .minimumScaleFactor(0.72)
    }

    private var unavailableMetadataSummary: String {
        [
            localized("No reset", language: language),
            "\(localized("Last updated", language: language)) —"
        ].joined(separator: " · ")
    }

    private func accessibilityLabel(for item: CapacityDisplayItem) -> String {
        [
            item.title(language: language),
            item.primaryValue(language: language),
            "\(localized("Provenance", language: language)): \(item.authorityLabel(language: language))",
            "\(localized("Status", language: language)): \(item.stabilityLabel(language: language))",
            "\(localized("Freshness", language: language)): \(item.freshnessLabel(language: language))",
            item.resetText(language: language),
            item.observedText(language: language),
            item.guidanceLabel(language: language)
        ].joined(separator: ", ")
    }

    private var unavailableStatus: String {
        if model.capacityRuntimeRecoveryRequired {
            return localized("Runtime recovery required", language: language)
        }
        if let error = model.capacityRefreshErrors.first {
            return error.category.localizedLabel(language: language)
        }
        return localized("No trusted capacity", language: language)
    }

    private var unavailableStatusColor: Color {
        if model.capacityRuntimeRecoveryRequired || !model.capacityRefreshErrors.isEmpty {
            return TokenPilotDesign.status(.warning)
        }
        return TokenPilotDesign.text(.secondary)
    }


    private var unavailableDetail: String {
        if model.capacityRuntimeRecoveryRequired {
            return localized("Capacity runtime recovery required", language: language)
        }
        if let error = model.capacityRefreshErrors.first {
            return localized(error.redactedMessage, language: language)
        }
        return localized("Connect providers in Settings", language: language)
    }

    private var unavailableGuidance: String {
        "\(localized("Next action", language: language)): \(localized("Open Provider Diagnostics", language: language))"
    }
}

struct ProviderOverviewList: View {
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.tokenPilotPercentDisplay) private var percentDisplay
    let snapshots: [ProviderSnapshot]
    let assessments: [CapacityAssessment]
    let presentations: [CapacityPresentation]
    let errors: [CapacityRefreshError]
    let runtimeRecoveryRequired: Bool
    var selectedHeroProvider: Provider? = nil
    var openDiagnostics: () -> Void = {}
    var refreshProviders: () -> Void = {}
    var onSelectProvider: (Provider) -> Void = { _ in }

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                TokenPilotSectionHeader(
                    title: localized("Providers", language: language),
                    systemImage: "list.bullet.rectangle"
                ) {
                    StatusBadge(label: "\(providerOrder.count)", color: TokenPilotDesign.text(.secondary))
                }

                if providerOrder.isEmpty {
                    EmptyInlineState(text: localized("No trusted capacity", language: language))
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(providerOrder.enumerated()), id: \.element) { index, provider in
                            providerRow(provider)
                            if index < providerOrder.count - 1 {
                                TokenPilotSeparator()
                                    .padding(.vertical, TokenPilotDesign.Spacing.lg)
                            }
                        }
                    }
                }
            }
        }
        // `.contain`, not `.combine`: each row already builds a full label with its percentage,
        // risk and reset. Combining flattened all of them into one element whose value was just the
        // provider names, so the whole point of this screen was inaudible.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(localized("Providers", language: language))
    }

    private var items: [CapacityDisplayItem] {
        capacityDisplayItems(assessments: assessments, presentations: presentations, percentDisplay: percentDisplay)
    }

    /// The item the summary card above is showing — the same ranking picks it unless pinned by user click.
    private var featuredItemID: CapacityDisplayItem.ID? {
        let sorted = items.sorted { capacityDisplayRank($0) > capacityDisplayRank($1) }
        if let selectedHeroProvider,
           let matched = sorted.first(where: { $0.provider == selectedHeroProvider }) {
            return matched.id
        }
        return sorted.first?.id
    }

    private var providerOrder: [Provider] {
        var ordered: [Provider] = []
        func append(_ provider: Provider) {
            if !ordered.contains(provider) {
                ordered.append(provider)
            }
        }

        for provider in snapshots.map(\.provider) {
            append(provider)
        }
        for provider in items.map(\.provider) {
            append(provider)
        }
        for provider in errors.map(\.provider) {
            append(provider)
        }
        return ordered
    }

    @ViewBuilder
    private func providerRow(_ provider: Provider) -> some View {
        let providerItems = items
            .filter { $0.provider == provider }
            .sorted { capacityDisplayRank($0) > capacityDisplayRank($1) }
        let providerErrors = errors.filter { $0.provider == provider }
        let snapshot = snapshots.first { $0.provider == provider }

        if providerItems.isEmpty {
            ProviderCapacityUnavailableRow(
                provider: provider,
                snapshot: snapshot,
                errors: providerErrors,
                runtimeRecoveryRequired: runtimeRecoveryRequired,
                openDiagnostics: openDiagnostics,
                refreshProviders: refreshProviders
            )
        } else {
            ProviderCapacityRow(
                provider: provider,
                items: providerItems,
                errors: providerErrors,
                isFeatured: providerItems.first?.id == featuredItemID,
                hideFeaturedPrimary: providerOrder.count == 1 && errors.isEmpty && !runtimeRecoveryRequired,
                canSelectHero: providerOrder.count > 1,
                onSelect: { onSelectProvider(provider) }
            )
        }
    }
}

struct ProviderCapacityRow: View {
    @Environment(\.tokenPilotLanguage) private var language
    let provider: Provider
    let items: [CapacityDisplayItem]
    let errors: [CapacityRefreshError]
    /// True when the summary card above already shows this row's reading in full.
    var isFeatured = false
    var hideFeaturedPrimary = false
    var canSelectHero = false
    var onSelect: () -> Void = {}

    var body: some View {
        let primary = items[0]

        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
            if isFeatured && hideFeaturedPrimary && items.count > 1 {
                HStack(spacing: TokenPilotDesign.Spacing.sm) {
                    ProviderSignatureMark(provider: provider, size: 20)
                    Text(localized(provider.displayName, language: language))
                        .font(TokenPilotDesign.Typography.captionStrong)
                        .foregroundStyle(TokenPilotDesign.text(.primary))
                    Text("· \(localized("Other windows", language: language))")
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(TokenPilotDesign.text(.secondary))
                }
            } else {
                Button {
                    if canSelectHero {
                        onSelect()
                    }
                } label: {
                    CompactProviderStatusRow(
                        provider: provider,
                        title: localized(provider.displayName, language: language),
                        subtitle: primary.seriesLabel(language: language),
                        value: primary.primaryValue(language: language),
                        valueColor: primary.valueColor,
                        providerMarkSize: 26
                    ) {
                        if primary.showsRiskStatusBadge {
                            StatusBadge(label: primary.statusLabel(language: language), color: primary.statusColor)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canSelectHero)

                if let progressPercent = primary.progressPercent {
                    ProgressLine(
                        percent: progressPercent,
                        color: primary.progressColor,
                        accessibilityLabel: "\(localized(provider.displayName, language: language)) \(localized("Limit percent", language: language))",
                        accessibilityValue: primary.progressAccessibilityValue(language: language)
                    )
                }

                providerEvidenceSummary(for: primary)
            }

            ForEach(Array(items.dropFirst())) { item in
                CapacitySignalLine(item: item, referenceItem: primary)
            }

            if let error = errors.first {
                CapacityErrorInline(error: error)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel(primary: primary))
    }

    private func providerEvidenceSummary(for item: CapacityDisplayItem) -> some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
            // Source, next action and pace are already on the summary card for the featured
            // reading; with one provider the two cards repeated the same three lines.
            if !isFeatured {
                compactProviderLine(item.truthSummary(language: language), color: TokenPilotDesign.text(.secondary))
                compactProviderLine(item.guidanceLabel(language: language), color: TokenPilotDesign.text(.secondary))
                let paceText = item.paceText(language: language)
                if !paceText.isEmpty {
                    compactProviderLine(paceText, color: item.paceZoneColor)
                }
            }
            providerMetadataLine(item.metadataSummary(language: language))
        }
    }

    @ViewBuilder
    private func compactProviderLine(_ text: String, color: Color) -> some View {
        if !text.isEmpty {
            Text(text)
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.74)
        }
    }

    private func providerMetadataLine(_ text: String) -> some View {
        Text(text)
            .font(TokenPilotDesign.Typography.micro)
            .foregroundStyle(TokenPilotDesign.text(.tertiary))
            .lineLimit(1)
            .minimumScaleFactor(0.72)
    }

    private func accessibilityLabel(primary: CapacityDisplayItem) -> String {
        [
            localized(provider.displayName, language: language),
            primary.seriesLabel(language: language),
            primary.primaryValue(language: language),
            primary.truthSummary(language: language),
            primary.guidanceLabel(language: language),
            primary.metadataSummary(language: language)
        ].joined(separator: ", ")
    }
}

struct CapacitySignalLine: View {
    @Environment(\.tokenPilotLanguage) private var language
    let item: CapacityDisplayItem
    let referenceItem: CapacityDisplayItem?

    init(item: CapacityDisplayItem, referenceItem: CapacityDisplayItem? = nil) {
        self.item = item
        self.referenceItem = referenceItem
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                Text(item.seriesLabel(language: language))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .lineLimit(1)

                // Right-aligned like the provider's own value above; after a fixed 58 pt label it
                // floated in the middle of the card.
                Spacer(minLength: 6)

                MetricValueText(value: item.primaryValue(language: language), figureFont: TokenPilotDesign.Typography.metricCompact, wordFont: TokenPilotDesign.Typography.captionStrong)
                    .monospacedDigit()
                    .foregroundStyle(item.valueColor)
                    .lineLimit(1)
            }

            Text(item.metadataSummary(language: language))
                .font(TokenPilotDesign.Typography.micro)
                .foregroundStyle(TokenPilotDesign.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.74)

            if shouldShowEvidenceSummary {
                Text(evidenceSummary)
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)
            }

            if let progressPercent = item.progressPercent {
                ProgressLine(
                    percent: progressPercent,
                    color: item.progressColor,
                    accessibilityLabel: item.title(language: language),
                    accessibilityValue: item.progressAccessibilityValue(language: language)
                )
            }
        }
    }

    private var shouldShowEvidenceSummary: Bool {
        guard let referenceItem else { return true }
        return item.truthSummary(language: language) != referenceItem.truthSummary(language: language) ||
            item.guidanceLabel(language: language) != referenceItem.guidanceLabel(language: language)
    }

    private var evidenceSummary: String {
        [
            item.truthSummary(language: language),
            item.guidanceLabel(language: language)
        ].joined(separator: " · ")
    }
}

struct ProviderCapacityUnavailableRow: View {
    @Environment(\.tokenPilotLanguage) private var language
    let provider: Provider
    let snapshot: ProviderSnapshot?
    let errors: [CapacityRefreshError]
    let runtimeRecoveryRequired: Bool
    var selectedHeroProvider: Provider? = nil
    var openDiagnostics: () -> Void = {}
    var refreshProviders: () -> Void = {}
    var onSelectProvider: (Provider) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
            CompactProviderStatusRow(
                provider: provider,
                title: localized(provider.displayName, language: language),
                subtitle: detailText,
                value: localized("Unavailable", language: language),
                valueColor: TokenPilotDesign.text(.secondary),
                providerMarkSize: 26
            ) {
                StatusBadge(label: statusLabel, color: statusColor)
            }

            // A button, as the same action already is in History. On Overview it was inert text
            // naming a screen the user then had to find — "Open Provider Diagnostics" lives in
            // Settings, and nothing said so.
            Button(action: performsRefresh ? refreshProviders : openDiagnostics) {
                Label {
                    Text(actionLabel)
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                } icon: {
                    Image(systemName: performsRefresh ? "arrow.clockwise" : "wrench.and.screwdriver")
                }
                .font(TokenPilotDesign.Typography.micro)
            }
            .tokenPilotGlassButton()
            .controlSize(.small)
            .focusable()

            if let error = errors.first {
                CapacityErrorInline(error: error)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(localized(provider.displayName, language: language)), \(statusLabel), \(detailText), \(guidanceText)")
    }


    private var statusLabel: String {
        if runtimeRecoveryRequired {
            return localized("Runtime recovery required", language: language)
        }
        if let error = errors.first {
            return error.category.localizedLabel(language: language)
        }
        if snapshot?.dataSource == .mock {
            return localized("Mock preview", language: language)
        }
        if snapshot?.dataSource == .manual || snapshot?.confidence == .manual {
            return localized("Manual source", language: language)
        }
        if snapshot?.isStale == true {
            return localized("Stale", language: language)
        }
        return localized("No trusted capacity", language: language)
    }

    private var statusColor: Color {
        if runtimeRecoveryRequired || !errors.isEmpty {
            return TokenPilotDesign.status(.warning)
        }
        if snapshot?.isStale == true {
            return TokenPilotDesign.status(.warning)
        }
        return TokenPilotDesign.text(.secondary)
    }


    private var performsRefresh: Bool {
        !runtimeRecoveryRequired && !errors.isEmpty
    }

    private var actionLabel: String {
        if runtimeRecoveryRequired {
            return localized("Open Provider Diagnostics", language: language)
        }
        if errors.isEmpty == false {
            return localized("Refresh provider", language: language)
        }
        return localized("Open Provider Diagnostics", language: language)
    }

    private var guidanceText: String {
        "\(localized("Next action", language: language)): \(actionLabel)"
    }

    private var detailText: String {
        if runtimeRecoveryRequired {
            return localized("Capacity runtime recovery required", language: language)
        }
        if let error = errors.first {
            return localized(error.redactedMessage, language: language)
        }
        if snapshot?.dataSource == .mock {
            return localized("Sample data is not live capacity", language: language)
        }
        if snapshot?.dataSource == .manual || snapshot?.confidence == .manual {
            return localized("Manual values are not live quota", language: language)
        }
        return localized("No trusted capacity presentation", language: language)
    }
}

struct CapacityErrorInline: View {
    @Environment(\.tokenPilotLanguage) private var language
    let error: CapacityRefreshError

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.sm) {
            Image(systemName: "exclamationmark.triangle")
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            Text(localized(error.redactedMessage, language: language))
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .lineLimit(2)
            Spacer(minLength: 0)
            SemanticChip(
                label: error.category.localizedLabel(language: language),
                systemImage: "info.circle",
                color: TokenPilotDesign.textSecondary
            )
        }
    }
}


private extension CapacityRefreshErrorCategory {
    func localizedLabel(language: TokenPilotLanguage) -> String {
        switch self {
        case .disabled: return localized("Disabled", language: language)
        case .sourceUnavailable: return localized("Source unavailable", language: language)
        case .authenticationRequired: return localized("Authentication required", language: language)
        case .processFailure: return localized("Process failure", language: language)
        case .timeout: return localized("Timeout", language: language)
        case .cancelled: return localized("Cancelled", language: language)
        case .malformedResponse: return localized("Malformed response", language: language)
        case .unsupportedSeries: return localized("Unsupported source", language: language)
        case .outputLimitExceeded: return localized("Output limit exceeded", language: language)
        }
    }
}

struct AlertsStatusRow: View {
    let text: String
    var isSnoozed: Bool = false
    var resumeActionLabel: String = ""
    var onResume: (() -> Void)? = nil

    var body: some View {
        GlassCard(
            padding: TokenPilotDesign.Spacing.md,
            surface: .cardMuted,
            cornerRadius: TokenPilotDesign.Radius.md
        ) {
            HStack(spacing: TokenPilotDesign.Spacing.md) {
                Image(systemName: isSnoozed ? "bell.slash" : "bell.badge")
                    .font(TokenPilotDesign.Typography.captionStrong)
                    .foregroundStyle(isSnoozed ? TokenPilotDesign.status(.warning) : TokenPilotDesign.text(.secondary))
                    .accessibilityHidden(true)

                Text(text)
                    .font(TokenPilotDesign.Typography.caption)
                    .monospacedDigit()
                    .foregroundStyle(TokenPilotDesign.text(.secondary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                Spacer(minLength: 0)

                if isSnoozed, let onResume {
                    Button(resumeActionLabel, action: onResume)
                        .tokenPilotGlassButton()
                        .controlSize(.mini)
                }
            }
        }
        .accessibilityElement(children: isSnoozed ? .contain : .combine)
        .accessibilityLabel(text)
    }
}
