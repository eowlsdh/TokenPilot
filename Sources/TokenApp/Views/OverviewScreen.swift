import SwiftUI
import StoreKit
import TokenCore

struct TokenPilotRootView: View {
    @ObservedObject var model: TokenPilotViewModel

    @State private var isRefreshHovered = false
    @State private var isPinHovered = false
    @State private var isCommandHovered = false
    @State private var showingShareCardPreview = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.requestReview) private var requestReview
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride
    @Environment(\.tokenPilotSemanticPalette) private var palette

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
                    OverviewScreen(model: model, onOpenShareCard: { showingShareCardPreview = true })
                case .history:
                    HistoryScreen(model: model)
                case .settings:
                    SettingsScreen(model: model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .overlay { screenShortcutButtons }
        .overlay {
            if model.isCommandPalettePresented {
                QuickCommandPaletteOverlay(model: model, showingShareCardPreview: $showingShareCardPreview)
            }
        }
        .sheet(isPresented: $showingShareCardPreview) {
            ShareCardPreviewSheet(model: model, isPresented: $showingShareCardPreview)
        }
        .environment(\.tokenPilotLanguage, model.settings.localization.language)
        .environment(\.tokenPilotPercentDisplay, model.settings.capacityPercentDisplay)
        .environment(\.locale, Locale(identifier: model.settings.localization.language.localeIdentifier ?? Locale.current.identifier))
        .padding(TokenPilotDesign.Spacing.xl)
        .frame(width: TokenPilotDesign.popoverWidth, height: TokenPilotDesign.popoverHeight)
        .foregroundStyle(TokenPilotDesign.text(.primary))
        .background(
            VisualEffectBackground(material: .sidebar, blendingMode: .behindWindow)
                .overlay(CockpitAmbientBackdrop(accentColor: ambientAccentColor))
        )
        .onChange(of: model.shouldTriggerStoreReview) { _, shouldPrompt in
            guard shouldPrompt else { return }
            model.consumeStoreReviewPrompt()
            requestReview()
        }
    }

    private var ambientAccentColor: Color {
        if let selected = model.selectedOverviewHeroProvider {
            return palette.accent(for: selected)
        }
        if let firstProvider = model.capacityAssessments.first?.observation.seriesID.provider {
            return palette.accent(for: firstProvider)
        }
        if let firstSnapshotProvider = model.overviewSnapshots.first?.provider {
            return palette.accent(for: firstSnapshotProvider)
        }
        return palette.status(.goal)
    }

    /// Invisible keyboard shortcuts for screen switching and cockpit utilities (⌘1/2/3, ⌘,, ⌘R, ⌘P, ⌘K, ⌘⇧M).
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
            Button(action: {
                guard !model.isRefreshing else { return }
                Task { await model.refresh(reason: .manual) }
            }) { EmptyView() }
                .keyboardShortcut("r", modifiers: .command)
                .accessibilityHidden(true)
            Button(action: { model.isPopoverPinned.toggle() }) { EmptyView() }
                .keyboardShortcut("p", modifiers: .command)
                .accessibilityHidden(true)
            Button(action: { model.isCommandPalettePresented.toggle() }) { EmptyView() }
                .keyboardShortcut("k", modifiers: .command)
                .accessibilityHidden(true)
            Button(action: { model.toggleFloatingHUD() }) { EmptyView() }
                .keyboardShortcut("m", modifiers: [.command, .shift])
                .accessibilityHidden(true)
        }
        .frame(width: 0, height: 0)
        .hidden()
    }

    private var header: some View {
        HStack(spacing: TokenPilotDesign.Spacing.sm) {
            TokenPilotBrandMark()
                .frame(width: 22, height: 22)

            Text(model.t("TokenPilot"))
                .font(TokenPilotDesign.Typography.cardTitle)
                .foregroundStyle(palette.text(.primary))
                .lineLimit(1)

            CockpitFreshnessPill(
                label: model.t(model.dataSourceMode.displayLabel),
                role: model.dataSourceMode.headerStatusRole,
                isLive: model.dataSourceMode == .live
            )

            if let lastUpdated = model.lastUpdatedText {
                Text("· \(lastUpdated)")
                    .font(TokenPilotDesign.Typography.micro)
                    .monospacedDigit()
                    .foregroundStyle(palette.text(.tertiary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
                    .help(model.t("Last updated"))
            }

            Spacer(minLength: 0)

            commandPaletteButton
            pinButton
            refreshButton
        }
        .frame(minHeight: 30)
    }

    private var navigation: some View {
        CockpitSegmentedTabBar(
            selection: $model.selectedScreen,
            items: [
                CockpitTabItem(
                    selection: .overview,
                    title: model.t(TokenPilotViewModel.Screen.overview.rawValue),
                    systemImage: "gauge.with.dots.needle.67percent"
                ),
                CockpitTabItem(
                    selection: .history,
                    title: model.t(TokenPilotViewModel.Screen.history.rawValue),
                    systemImage: "chart.xyaxis.line"
                ),
                CockpitTabItem(
                    selection: .settings,
                    title: model.t(TokenPilotViewModel.Screen.settings.rawValue),
                    systemImage: "slider.horizontal.3"
                )
            ]
        )
        .accessibilityLabel(model.t("Screen"))
        .help(model.t("Switch screens with ⌘1, ⌘2, ⌘3"))
    }

    private var commandPaletteButton: some View {
        Button {
            model.isCommandPalettePresented.toggle()
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "command")
                    .font(.system(size: 10, weight: .semibold))
                Text("K")
                    .font(TokenPilotDesign.Typography.micro.monospaced())
            }
            .padding(.horizontal, 7)
            .frame(height: 24)
            .background(
                Capsule()
                    .fill(
                        isCommandHovered
                            ? (colorScheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.07))
                            : (colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.04))
                    )
            )
            .overlay(
                Capsule()
                    .stroke(palette.borderColor().opacity(0.6), lineWidth: palette.borderWidth())
            )
        }
        .buttonStyle(.plain)
        .foregroundStyle(isCommandHovered ? palette.text(.primary) : palette.text(.secondary))
        .onHover { hovering in
            if reduceMotion {
                isCommandHovered = hovering
            } else {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                    isCommandHovered = hovering
                }
            }
        }
        .accessibilityLabel(model.t("Commands"))
        .help("\(model.t("Commands")) (⌘K)")
        .focusable()
    }

    private var pinButton: some View {
        Button {
            model.isPopoverPinned.toggle()
        } label: {
            Image(systemName: model.isPopoverPinned ? "pin.fill" : "pin")
                .font(TokenPilotDesign.Typography.glyph)
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(
                            (model.isPopoverPinned || isPinHovered)
                                ? (colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
                                : Color.clear
                        )
                )
        }
        .buttonStyle(.plain)
        .foregroundStyle(model.isPopoverPinned ? palette.status(.goal) : (isPinHovered ? palette.text(.primary) : palette.text(.secondary)))
        .onHover { hovering in
            if reduceMotion {
                isPinHovered = hovering
            } else {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                    isPinHovered = hovering
                }
            }
        }
        .accessibilityLabel(model.t(model.isPopoverPinned ? "Unpin popover" : "Pin popover"))
        .help("\(model.t(model.isPopoverPinned ? "Unpin popover" : "Pin popover")) (⌘P)")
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
            .frame(width: 26, height: 26)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isRefreshHovered ? (colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.05)) : Color.clear)
            )
        }
        .buttonStyle(.plain)
        .foregroundStyle(isRefreshHovered ? palette.text(.primary) : palette.text(.secondary))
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
        .accessibilityLabel(model.t("Refresh"))
        .accessibilityValue(model.isRefreshing ? model.t("Refreshing") : model.t("Ready"))
        .help("\(model.t("Refresh")) (⌘R)")
        .focusable()
    }

    private var refreshArrowRotation: Double {
        isRefreshHovered ? 50 : 0
    }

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
            return .calm
        case .experimental, .compatibilityBridge:
            return .warning
        case .local, .manual, .stale, .mock, .disconnected:
            return .neutral
        }
    }
}

// MARK: - Overview Screen

struct OverviewScreen: View {
    @ObservedObject var model: TokenPilotViewModel
    var onOpenShareCard: () -> Void = {}

    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.section) {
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

                if !hasNoOverviewData {
                    quickActionDock
                }

                AlertsStatusRow(
                    text: model.alertsSnoozeUntilText ?? model.alertStatusText,
                    isSnoozed: model.isAlertsSnoozed,
                    resumeActionLabel: model.t("Resume alerts"),
                    snoozeActionLabel: model.t("1h"),
                    onResume: { model.resumeAlerts() },
                    onSnooze: { model.snoozeAlerts(forHours: 1) }
                )
            }
            .padding(.bottom, TokenPilotDesign.Spacing.section)
        }
    }

    private var quickActionDock: some View {
        HStack(spacing: TokenPilotDesign.Spacing.xs) {
            CockpitActionButton(
                title: model.t("Mini HUD"),
                systemImage: model.isFloatingHUDVisible ? "pip.exit" : "pip.enter",
                tint: model.isFloatingHUDVisible ? palette.status(.goal) : nil,
                isCompact: true,
                isGhost: true,
                action: { model.toggleFloatingHUD() }
            )
            .help("\(model.t("Toggle Floating HUD")) (⌘⇧M)")

            CockpitActionButton(
                title: model.t("Share Card"),
                systemImage: "photo.on.rectangle.angled",
                isCompact: true,
                isGhost: true,
                action: onOpenShareCard
            )

            Spacer(minLength: 0)

            CockpitActionButton(
                title: model.t("Copy summary"),
                systemImage: "doc.on.doc",
                isCompact: true,
                isGhost: true,
                action: { model.copyUsageSummaryToPasteboard() }
            )
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.t("Quick actions"))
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
            .buttonStyle(.plain)
            .font(TokenPilotDesign.Typography.captionStrong)
            .foregroundStyle(Color.white)
            .padding(.horizontal, TokenPilotDesign.Spacing.md)
            .padding(.vertical, 6)
            .background(Capsule().fill(TokenPilotDesign.status(.goal)))
            .focusable()
        }
    }
}

// MARK: - Welcome Onboarding Card

struct WelcomeOnboardingCard: View {
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.tokenPilotSemanticPalette) private var palette
    @Environment(\.colorScheme) private var colorScheme

    private let primaryOnboardingProviders: [Provider] = [.claude, .codex, .gemini, .opencode]

    var body: some View {
        GlassCard(
            padding: 18,
            surface: .cardElevated,
            cornerRadius: TokenPilotDesign.Radius.lg,
            accentGlow: palette.status(.goal)
        ) {
            VStack(alignment: .center, spacing: TokenPilotDesign.Spacing.lg) {
                VStack(spacing: TokenPilotDesign.Spacing.sm) {
                    ZStack {
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [
                                        palette.status(.goal).opacity(colorScheme == .dark ? 0.34 : 0.22),
                                        palette.status(.calm).opacity(colorScheme == .dark ? 0.14 : 0.08),
                                        .clear
                                    ],
                                    center: .center,
                                    startRadius: 4,
                                    endRadius: 34
                                )
                            )
                            .frame(width: 68, height: 68)
                            .accessibilityHidden(true)

                        TokenPilotBrandMark()
                            .frame(width: 40, height: 40)
                    }

                    Text(model.t("Connect your AI coding assistants"))
                        .font(TokenPilotDesign.Typography.appTitle)
                        .foregroundStyle(palette.text(.primary))
                        .multilineTextAlignment(.center)

                    Text(model.t("Pick the tools you use, then detect local usage metadata in one click. No account, no cookies, no telemetry."))
                        .font(TokenPilotDesign.Typography.explanation)
                        .foregroundStyle(palette.text(.secondary))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)

                TokenPilotSeparator()

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                    Text(model.t("1. Choose your tools"))
                        .font(TokenPilotDesign.Typography.captionStrong)
                        .foregroundStyle(palette.text(.secondary))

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
                        .foregroundStyle(palette.text(.secondary))

                    HStack(spacing: TokenPilotDesign.Spacing.sm) {
                        Button {
                            Task { await model.checkAllConnections() }
                        } label: {
                            Label(model.t("Auto-detect sources"), systemImage: "sparkle.magnifyingglass")
                                .font(TokenPilotDesign.Typography.label.weight(.semibold))
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, TokenPilotDesign.Spacing.lg)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity)
                                .background(
                                    Capsule()
                                        .fill(
                                            LinearGradient(
                                                colors: [palette.status(.calm), palette.status(.goal)],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                )
                                .overlay(
                                    Capsule()
                                        .stroke(Color.white.opacity(colorScheme == .dark ? 0.25 : 0.45), lineWidth: 0.75)
                                )
                        }
                        .buttonStyle(.plain)
                        .focusable()

                        Button {
                            model.selectedScreen = .settings
                        } label: {
                            Label(model.t("Open Settings"), systemImage: "slider.horizontal.3")
                                .font(TokenPilotDesign.Typography.label.weight(.medium))
                                .foregroundStyle(palette.text(.primary))
                                .padding(.horizontal, TokenPilotDesign.Spacing.lg)
                                .padding(.vertical, 8)
                                .background(
                                    Capsule()
                                        .fill(
                                            colorScheme == .dark
                                                ? Color.white.opacity(0.06)
                                                : Color.white.opacity(0.75)
                                        )
                                )
                                .overlay(
                                    Capsule()
                                        .stroke(palette.borderColor(emphasized: true), lineWidth: palette.borderWidth())
                                )
                        }
                        .buttonStyle(.plain)
                        .focusable()
                    }

                    Button {
                        model.settings.showMockDataWhenDisconnected = true
                    } label: {
                        Text(model.t("Try sample preview"))
                            .font(TokenPilotDesign.Typography.caption)
                            .foregroundStyle(palette.status(.goal))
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
        let accent = palette.accent(for: provider)
        return Button {
            model.setProvider(provider, isEnabled: !isOn)
        } label: {
            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                ProviderSignatureMark(provider: provider, size: 18)
                    .saturation(isOn ? 1 : 0)
                    .opacity(isOn ? 1 : 0.45)

                Text(model.providerDisplayName(provider))
                    .font(TokenPilotDesign.Typography.label.weight(isOn ? .semibold : .medium))
                    .foregroundStyle(isOn ? palette.text(.primary) : palette.text(.secondary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 0)

                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(TokenPilotDesign.Typography.captionStrong)
                    .foregroundStyle(isOn ? accent : palette.text(.tertiary))
            }
            .padding(.horizontal, TokenPilotDesign.Spacing.md)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            isOn
                                ? (colorScheme == .dark ? Color.white.opacity(0.06) : Color.white.opacity(0.84))
                                : (colorScheme == .dark ? Color.white.opacity(0.025) : Color.black.opacity(0.03))
                        )
                    if isOn {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(accent.opacity(colorScheme == .dark ? 0.18 : 0.10))
                    }
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        isOn ? accent.opacity(0.75) : palette.borderColor(),
                        lineWidth: palette.borderWidth(emphasized: isOn)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .focusable()
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }
}

// MARK: - Capacity Display Model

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

    func shortPaceLabel(language: TokenPilotLanguage) -> String {
        localized(zoneLabel(paceZone?.zone ?? .safe), language: language)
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

func capacityDisplayItems(
    assessments: [CapacityAssessment],
    presentations: [CapacityPresentation],
    percentDisplay: CapacityPercentDisplay
) -> [CapacityDisplayItem] {
    Array(zip(assessments, presentations)).map {
        CapacityDisplayItem(assessment: $0.0, presentation: $0.1, percentDisplay: percentDisplay)
    }
}

func capacityDisplayRank(_ item: CapacityDisplayItem) -> Int {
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

// MARK: - Hero Usage Summary Cockpit Card

struct UsageSummaryCard: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.tokenPilotPercentDisplay) private var percentDisplay
    @Environment(\.tokenPilotSemanticPalette) private var palette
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

    private var heroProviders: [Provider] {
        var seen = Set<Provider>()
        var ordered: [Provider] = []
        for item in items.sorted(by: { capacityDisplayRank($0) > capacityDisplayRank($1) }) {
            if seen.insert(item.provider).inserted {
                ordered.append(item.provider)
            }
        }
        return ordered
    }

    private func primaryContent(for item: CapacityDisplayItem) -> some View {
        let isUrgentRisk = item.assessment.risk == .critical || item.assessment.risk == .warning
        let providerAccent = palette.accent(for: item.provider)
        let heroGlowColor: Color? = isUrgentRisk ? item.statusColor : nil
        let showAlertBadge = isUrgentRisk || item.assessment.risk == .stale
        let metricColor: Color = isUrgentRisk ? item.statusColor : palette.text(.primary)

        return GlassCard(
            padding: 15,
            surface: .cardElevated,
            cornerRadius: TokenPilotDesign.Radius.card,
            accentGlow: heroGlowColor,
            topAccentEdge: isUrgentRisk ? item.statusColor : providerAccent
        ) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.sm) {
                    ProviderSignatureMark(provider: item.provider, size: 22)

                    Text(item.title(language: language))
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)

                    Spacer(minLength: 0)

                    if model.selectedOverviewHeroProvider != nil {
                        CockpitActionButton(
                            title: localized("Auto", language: language),
                            isCompact: true,
                            isGhost: true,
                            action: { model.selectedOverviewHeroProvider = nil }
                        )
                    }

                    SemanticChip(
                        label: item.provenanceLabel(language: language),
                        role: .truth
                    )
                    .help(item.truthSummary(language: language))

                    if item.showsRiskStatusBadge && showAlertBadge {
                        StatusBadge(label: item.statusLabel(language: language), color: item.statusColor)
                    }
                }

                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
                    MetricValueText(
                        value: item.primaryValue(language: language),
                        figureFont: TokenPilotDesign.Typography.heroDisplay,
                        wordFont: TokenPilotDesign.Typography.cardTitle,
                        figureTracking: -1.4
                    )
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(metricColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)

                    Spacer(minLength: 0)

                    if let resetAt = item.resetAt, resetAt > Date() {
                        HStack(spacing: TokenPilotDesign.Spacing.xs) {
                            Image(systemName: "clock")
                                .font(TokenPilotDesign.Typography.chipGlyph)
                                .foregroundStyle(palette.text(.tertiary))
                                .accessibilityHidden(true)
                            Text(localized("Reset in", language: language))
                            LiveResetCountdown(resetAt: resetAt)
                        }
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(palette.text(.secondary))
                        .lineLimit(1)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(
                            Capsule()
                                .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.045))
                        )
                        .help(item.resetText(language: language))
                    } else {
                        metadataLine(item.resetText(language: language))
                    }
                }

                if let progressPercent = item.progressPercent {
                    CockpitSegmentedBar(
                        percent: progressPercent,
                        color: item.progressColor,
                        height: 7,
                        showThresholdTicks: false,
                        accessibilityLabel: localized("Limit percent", language: language),
                        accessibilityValue: item.progressAccessibilityValue(language: language)
                    )
                }

                let cells = telemetryCells(for: item)
                if cells.count >= 2 {
                    CockpitTelemetryStrip(cells: cells, frameless: true)
                } else {
                    let paceText = item.paceText(language: language)
                    if !paceText.isEmpty {
                        compactSummaryLine(paceText, color: item.paceZoneColor)
                    }
                    if let todayText = todayUsageSummaryText {
                        compactSummaryLine(todayText, color: palette.text(.secondary))
                    }
                }

                if item.assessment.actionKey != .waitForReset {
                    compactSummaryLine(item.guidanceLabel(language: language), color: palette.text(.secondary))
                }

                if let recommendation = model.smartPilotRecommendation(for: item.assessment) {
                    Button {
                        model.toggleOverviewHeroProvider(recommendation.recommendedProvider)
                    } label: {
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
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(TokenPilotDesign.Typography.chipGlyph)
                                .accessibilityHidden(true)
                        }
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(palette.text(.secondary))
                        .padding(.vertical, 2)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .focusable()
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

    private func telemetryCells(for item: CapacityDisplayItem) -> [CockpitTelemetryCell] {
        var cells: [CockpitTelemetryCell] = []
        let metrics = model.overviewUsage.metrics
        if metrics.totalTokens > 0 {
            let costDetail: String? = metrics.estimatedCostUSD > 0
                ? "\(model.formattedCost(metrics.estimatedCostUSD)) \(localized("est.", language: language))"
                : nil
            cells.append(
                CockpitTelemetryCell(
                    id: "today",
                    label: localized("Today", language: language),
                    value: "\(TokenPilotFormatters.compactNumber(metrics.totalTokens)) \(localized("tok", language: language))",
                    detail: costDetail
                )
            )
        }

        let throughput = model.throughputReading
        if throughput.hasActivity {
            let perMinute: String
            if throughput.tokensPerMinute >= 1_000 {
                perMinute = "\(Int(throughput.tokensPerMinute / 1_000))K"
            } else if throughput.tokensPerMinute >= 1 {
                perMinute = String(format: "%.1f", throughput.tokensPerMinute)
            } else {
                perMinute = "<1"
            }
            cells.append(
                CockpitTelemetryCell(
                    id: "burn",
                    label: localized("Burn rate", language: language),
                    value: "~\(perMinute)/min",
                    detail: "\(throughput.windowMinutes)m"
                )
            )
        }

        if let projection = item.paceProjection {
            let zone = item.paceZone?.zone
            let highlightZoneColor: Color? = (zone == .hot || zone == .steady) ? item.paceZoneColor : nil
            cells.append(
                CockpitTelemetryCell(
                    id: "pace",
                    label: localized("Est. empty", language: language),
                    value: "~\(TokenPilotFormatters.compactRemainingTime(until: projection.estimatedExhaustionAt, language: language))",
                    detail: item.shortPaceLabel(language: language),
                    valueColor: highlightZoneColor
                )
            )
        }

        return cells
    }

    private var unavailableContent: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                capacityHeader(
                    value: "—",
                    detail: localized("Capacity unavailable", language: language),
                    valueColor: palette.text(.secondary),
                    statusLabel: unavailableStatus,
                    statusColor: unavailableStatusColor
                )

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                    compactSummaryLine(unavailableDetail, color: palette.text(.secondary))
                    compactSummaryLine(unavailableGuidance, color: palette.text(.secondary))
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
                    .foregroundStyle(palette.text(.secondary))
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
            .foregroundStyle(palette.text(.tertiary))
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

// MARK: - Provider Overview List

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
        if providerOrder.count >= 2 {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.sm) {
                    Text(localized("Providers", language: language))
                        .font(TokenPilotDesign.Typography.captionStrong)
                        .foregroundStyle(TokenPilotDesign.textSecondary)

                    Text("\(providerOrder.count)")
                        .font(TokenPilotDesign.Typography.micro)
                        .monospacedDigit()
                        .foregroundStyle(TokenPilotDesign.textTertiary)

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 2)

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 8),
                        GridItem(.flexible(), spacing: 8)
                    ],
                    spacing: 8
                ) {
                    ForEach(providerOrder, id: \.self) { provider in
                        bentoCell(for: provider)
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(localized("Providers", language: language))
        } else {
            GlassCard(padding: TokenPilotDesign.cardPaddingCompact) {
                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                    TokenPilotSectionHeader(
                        title: localized("Providers", language: language)
                    ) {
                        Text("\(providerOrder.count)")
                            .font(TokenPilotDesign.Typography.micro)
                            .monospacedDigit()
                            .foregroundStyle(TokenPilotDesign.textSecondary)
                    }

                    if providerOrder.isEmpty {
                        EmptyInlineState(text: localized("No trusted capacity", language: language))
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(providerOrder.enumerated()), id: \.element) { index, provider in
                                if index > 0 {
                                    TokenPilotSeparator()
                                }
                                providerRow(provider)
                            }
                        }
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(localized("Providers", language: language))
        }
    }

    private var items: [CapacityDisplayItem] {
        capacityDisplayItems(assessments: assessments, presentations: presentations, percentDisplay: percentDisplay)
    }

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

    private func isHealthyLocalActivity(snapshot: ProviderSnapshot?, errors: [CapacityRefreshError]) -> Bool {
        guard errors.isEmpty, !runtimeRecoveryRequired, let snapshot, !snapshot.isStale else { return false }
        switch snapshot.dataSource {
        case .officialStatusline, .officialTelemetry, .localLog:
            return true
        case .officialManagementAPI, .officialUsageAPI, .webUsage, .experimentalCLI, .estimated:
            return snapshot.todayTokens > 0
        case .manual, .mock, .unknown:
            return false
        }
    }

    @ViewBuilder
    private func bentoCell(for provider: Provider) -> some View {
        let providerItems = items
            .filter { $0.provider == provider }
            .sorted { capacityDisplayRank($0) > capacityDisplayRank($1) }
        let providerErrors = errors.filter { $0.provider == provider }
        let snapshot = snapshots.first { $0.provider == provider }

        if let primary = providerItems.first {
            ProviderBentoTile(
                provider: provider,
                primary: primary,
                secondaryCount: max(providerItems.count - 1, 0),
                snapshot: snapshot,
                isFeatured: primary.id == featuredItemID,
                onSelect: { onSelectProvider(provider) }
            )
        } else if isHealthyLocalActivity(snapshot: snapshot, errors: providerErrors), let snapshot {
            ProviderLocalActivityBentoTile(
                provider: provider,
                snapshot: snapshot,
                onTap: openDiagnostics
            )
        } else {
            ProviderUnavailableBentoTile(
                provider: provider,
                errors: providerErrors,
                runtimeRecoveryRequired: runtimeRecoveryRequired,
                performsRefresh: !runtimeRecoveryRequired && !providerErrors.isEmpty,
                action: (!runtimeRecoveryRequired && !providerErrors.isEmpty) ? refreshProviders : openDiagnostics
            )
        }
    }

    @ViewBuilder
    private func providerRow(_ provider: Provider) -> some View {
        let providerItems = items
            .filter { $0.provider == provider }
            .sorted { capacityDisplayRank($0) > capacityDisplayRank($1) }
        let providerErrors = errors.filter { $0.provider == provider }
        let snapshot = snapshots.first { $0.provider == provider }

        if providerItems.isEmpty {
            if isHealthyLocalActivity(snapshot: snapshot, errors: providerErrors), let snapshot {
                ProviderLocalActivityBentoTile(
                    provider: provider,
                    snapshot: snapshot,
                    onTap: openDiagnostics
                )
            } else {
                ProviderCapacityUnavailableRow(
                    provider: provider,
                    snapshot: snapshot,
                    errors: providerErrors,
                    runtimeRecoveryRequired: runtimeRecoveryRequired,
                    openDiagnostics: openDiagnostics,
                    refreshProviders: refreshProviders
                )
            }
        } else {
            ProviderCapacityRow(
                provider: provider,
                items: providerItems,
                snapshot: snapshot,
                errors: providerErrors,
                isFeatured: providerItems.first?.id == featuredItemID,
                hideFeaturedPrimary: providerOrder.count == 1 && errors.isEmpty && !runtimeRecoveryRequired,
                canSelectHero: providerOrder.count > 1,
                onSelect: { onSelectProvider(provider) }
            )
        }
    }
}

private struct ProviderBentoTile: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.tokenPilotSemanticPalette) private var palette
    let provider: Provider
    let primary: CapacityDisplayItem
    let secondaryCount: Int
    var snapshot: ProviderSnapshot? = nil
    let isFeatured: Bool
    let onSelect: () -> Void

    @State private var isHovered = false

    var body: some View {
        let accent = palette.accent(for: provider)
        let isUrgent = primary.assessment.risk == .warning || primary.assessment.risk == .critical
        let metricColor = isUrgent ? primary.statusColor : palette.text(.primary)
        let borderTint = isFeatured ? accent.opacity(colorScheme == .dark ? 0.55 : 0.45) : (isHovered ? palette.borderColor(emphasized: true) : Color.clear)

        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    ProviderSignatureMark(provider: provider, size: 18)

                    Text(localized(provider.displayName, language: language))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Spacer(minLength: 0)

                    if isFeatured {
                        Circle()
                            .fill(accent)
                            .frame(width: 5.5, height: 5.5)
                            .accessibilityHidden(true)
                    }
                }

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    MetricValueText(
                        value: primary.primaryValue(language: language),
                        figureFont: .system(size: 17, weight: .bold, design: .monospaced),
                        wordFont: TokenPilotDesign.Typography.captionStrong
                    )
                    .monospacedDigit()
                    .foregroundStyle(metricColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                    Spacer(minLength: 0)

                    Text(primary.seriesLabel(language: language))
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(palette.text(.tertiary))
                        .lineLimit(1)
                }

                if let progressPercent = primary.progressPercent {
                    CockpitSegmentedBar(
                        percent: progressPercent,
                        color: primary.progressColor,
                        height: 4,
                        showThresholdTicks: false,
                        accessibilityLabel: "\(localized(provider.displayName, language: language)) \(localized("Limit percent", language: language))",
                        accessibilityValue: primary.progressAccessibilityValue(language: language)
                    )
                } else {
                    Text(primary.provenanceLabel(language: language))
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(palette.text(.tertiary))
                        .lineLimit(1)
                }

                HStack(spacing: 4) {
                    Text(footerText)
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(palette.text(.tertiary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Spacer(minLength: 0)

                    if secondaryCount > 0 {
                        Text("+\(secondaryCount)")
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(palette.text(.tertiary))
                    }
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(cornerRadius: 12, surface: (isFeatured || isHovered) ? .cardElevated : .card)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(borderTint, lineWidth: isFeatured ? 1 : 0.75)
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        .help("\(primary.truthSummary(language: language)) · \(primary.guidanceLabel(language: language))")
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(localized(provider.displayName, language: language)), \(primary.primaryValue(language: language)), \(primary.seriesLabel(language: language))")
    }

    private var footerText: String {
        if let resetAt = primary.resetAt, resetAt > Date() {
            return TokenPilotFormatters.compactRemainingTime(until: resetAt, language: language)
        }
        if let snapshot, snapshot.todayTokens > 0 {
            return "\(TokenPilotFormatters.compactNumber(snapshot.todayTokens)) \(localized("tok", language: language))"
        }
        return primary.provenanceLabel(language: language)
    }
}

private struct ProviderLocalActivityBentoTile: View {
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.tokenPilotSemanticPalette) private var palette
    let provider: Provider
    let snapshot: ProviderSnapshot
    let onTap: () -> Void

    @State private var isHovered = false

    var body: some View {
        let accent = palette.accent(for: provider)
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    ProviderSignatureMark(provider: provider, size: 18)

                    Text(localized(provider.displayName, language: language))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Spacer(minLength: 0)
                }

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(TokenPilotFormatters.compactNumber(snapshot.todayTokens)) \(localized("tok", language: language))")
                        .font(.system(size: 16, weight: .bold, design: .monospaced))
                        .monospacedDigit()
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Spacer(minLength: 0)

                    Text(localized("Today", language: language))
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(palette.text(.tertiary))
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(palette.surface(.progressTrack))
                        Capsule().fill(accent.opacity(0.65)).frame(width: geo.size.width * 0.35)
                    }
                }
                .frame(height: 4)

                Text(localized("Local activity", language: language))
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(palette.text(.tertiary))
                    .lineLimit(1)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(cornerRadius: 12, surface: isHovered ? .cardElevated : .card)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
        .help(localized("Local activity, not provider quota", language: language))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(localized(provider.displayName, language: language)), \(TokenPilotFormatters.compactNumber(snapshot.todayTokens)) \(localized("tok", language: language)), \(localized("Local activity", language: language))")
    }
}

private struct ProviderUnavailableBentoTile: View {
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.tokenPilotSemanticPalette) private var palette
    let provider: Provider
    let errors: [CapacityRefreshError]
    let runtimeRecoveryRequired: Bool
    let performsRefresh: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    ProviderSignatureMark(provider: provider, size: 18)

                    Text(localized(provider.displayName, language: language))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Spacer(minLength: 0)
                }

                Text(localized("Unavailable", language: language))
                    .font(TokenPilotDesign.Typography.captionStrong)
                    .foregroundStyle(palette.status(.warning))
                    .lineLimit(1)

                Text(performsRefresh ? localized("Refresh provider", language: language) : localized("Open Provider Diagnostics", language: language))
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(palette.text(.secondary))
                    .lineLimit(1)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(cornerRadius: 12, surface: isHovered ? .cardElevated : .cardMuted)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

struct ProviderCapacityRow: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.tokenPilotSemanticPalette) private var palette
    let provider: Provider
    let items: [CapacityDisplayItem]
    var snapshot: ProviderSnapshot? = nil
    let errors: [CapacityRefreshError]
    var isFeatured = false
    var hideFeaturedPrimary = false
    var canSelectHero = false
    var onSelect: () -> Void = {}

    @State private var isHovered = false

    var body: some View {
        let primary = items[0]
        let accent = palette.accent(for: provider)
        let isUrgent = primary.assessment.risk == .warning || primary.assessment.risk == .critical
        let rowValueColor = isUrgent ? primary.valueColor : palette.text(.primary)
        let showAccentBar = (isFeatured && canSelectHero) || (isHovered && canSelectHero)

        HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.sm) {
            if showAccentBar {
                RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                    .fill(accent)
                    .frame(width: 2.5)
                    .padding(.vertical, 2)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                if isFeatured && hideFeaturedPrimary && items.count > 1 {
                    HStack(spacing: TokenPilotDesign.Spacing.sm) {
                        ProviderSignatureMark(provider: provider, size: 18)
                        Text(localized(provider.displayName, language: language))
                            .font(TokenPilotDesign.Typography.captionStrong)
                            .foregroundStyle(palette.text(.primary))
                        Text("· \(localized("Other windows", language: language))")
                            .font(TokenPilotDesign.Typography.caption)
                            .foregroundStyle(palette.text(.secondary))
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
                            valueColor: rowValueColor,
                            providerMarkSize: 20
                        ) {
                            if primary.showsRiskStatusBadge && isUrgent {
                                StatusBadge(label: primary.statusLabel(language: language), color: primary.statusColor)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSelectHero)

                    if let progressPercent = primary.progressPercent {
                        CockpitSegmentedBar(
                            percent: progressPercent,
                            color: primary.progressColor,
                            height: 4,
                            showThresholdTicks: false,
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
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(subCardFill)
        )
        .onHover { hovering in
            isHovered = hovering
        }
        .help("\(primary.truthSummary(language: language)) · \(primary.guidanceLabel(language: language))")
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel(primary: primary))
    }

    private var subCardFill: Color {
        if isHovered && canSelectHero {
            return colorScheme == .dark ? Color.white.opacity(0.04) : Color.black.opacity(0.03)
        }
        return Color.clear
    }

    private func providerEvidenceSummary(for item: CapacityDisplayItem) -> some View {
        HStack(spacing: TokenPilotDesign.Spacing.sm) {
            providerMetadataLine(item.resetText(language: language))
            if item.assessment.actionKey != .waitForReset {
                providerMetadataLine("· \(item.actionLabel(language: language))")
            }
            Spacer(minLength: 0)
            if let snapshot, snapshot.todayTokens > 0, !isFeatured {
                Text("\(TokenPilotFormatters.compactNumber(snapshot.todayTokens)) \(localized("tok", language: language))")
                    .font(TokenPilotDesign.Typography.micro)
                    .monospacedDigit()
                    .foregroundStyle(palette.text(.tertiary))
            }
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
            .foregroundStyle(palette.text(.tertiary))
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
        let isUrgent = item.assessment.risk == .warning || item.assessment.risk == .critical
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.sm) {
                Text(item.seriesLabel(language: language))
                    .font(TokenPilotDesign.Typography.captionStrong)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .lineLimit(1)

                Text("· \(item.resetText(language: language))")
                    .font(TokenPilotDesign.Typography.micro)
                    .foregroundStyle(TokenPilotDesign.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.74)

                Spacer(minLength: 6)

                MetricValueText(value: item.primaryValue(language: language), figureFont: TokenPilotDesign.Typography.metricCompact, wordFont: TokenPilotDesign.Typography.captionStrong)
                    .monospacedDigit()
                    .foregroundStyle(isUrgent ? item.valueColor : TokenPilotDesign.textPrimary)
                    .lineLimit(1)
            }

            if let progressPercent = item.progressPercent {
                CockpitSegmentedBar(
                    percent: progressPercent,
                    color: item.progressColor,
                    height: 4,
                    showThresholdTicks: false,
                    accessibilityLabel: item.title(language: language),
                    accessibilityValue: item.progressAccessibilityValue(language: language)
                )
            }
        }
        .help("\(item.metadataSummary(language: language))\(shouldShowEvidenceSummary ? " · \(evidenceSummary)" : "")")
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
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.tokenPilotSemanticPalette) private var palette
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
                valueColor: palette.text(.secondary),
                providerMarkSize: 26
            ) {
                StatusBadge(label: statusLabel, color: statusColor)
            }

            CockpitActionButton(
                title: actionLabel,
                systemImage: performsRefresh ? "arrow.clockwise" : "wrench.and.screwdriver",
                isCompact: true,
                action: performsRefresh ? refreshProviders : openDiagnostics
            )

            if let error = errors.first {
                CapacityErrorInline(error: error)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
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
