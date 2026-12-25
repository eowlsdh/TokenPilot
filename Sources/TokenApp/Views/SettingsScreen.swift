import SwiftUI
import TokenCore

struct TokenPilotSettingsWindowView: View {
    @ObservedObject var model: TokenPilotViewModel

    private var attentionCount: Int {
        model.providerDiagnostics.filter { $0.status != .connected && $0.status != .disabled }.count
    }

    private var hasEffectiveAlerts: Bool {
        guard model.settings.globalNotificationsEnabled else { return false }
        let macReady = model.settings.macOSNotificationsEnabled && model.settings.notificationPermissionStatus == .granted
        let tgReady = model.settings.telegramNotificationsEnabled &&
            model.settings.telegram.isEnabled &&
            model.hasSavedTelegramToken &&
            !model.settings.telegram.chatID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let dcReady = model.settings.discordNotificationsEnabled &&
            model.settings.discord.isEnabled &&
            model.hasSavedDiscordWebhook
        return macReady || tgReady || dcReady
    }

    var body: some View {
        SettingsSidebarWindow(
            model: model,
            attentionCount: attentionCount,
            hasEffectiveAlerts: hasEffectiveAlerts
        ) { category in
            SettingsScreen(model: model, isStandaloneWindow: true, selectedCategory: category)
        }
        .environment(\.tokenPilotLanguage, model.settings.localization.language)
        .environment(\.tokenPilotPercentDisplay, model.settings.capacityPercentDisplay)
        .environment(\.locale, Locale(identifier: model.settings.localization.language.localeIdentifier ?? Locale.current.identifier))
        .foregroundStyle(TokenPilotDesign.text(.primary))
        .background(
            VisualEffectBackground(material: .sidebar, blendingMode: .behindWindow)
                .overlay(CockpitAmbientBackdrop(accentColor: TokenPilotDesign.goal))
        )
    }
}

struct SettingsScreen: View {
    @ObservedObject var model: TokenPilotViewModel
    var isStandaloneWindow: Bool = false
    var selectedCategory: SettingsWindowCategory? = nil
    @State private var scrollPosition = ScrollPosition(edge: .top)
    @State private var revealCount = 0
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        Group {
            if let selectedCategory {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: TokenPilotDesign.sectionSpacing) {
                        categoryContent(selectedCategory)
                    }
                    .padding(.bottom, TokenPilotDesign.Spacing.xl)
                }
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: TokenPilotDesign.sectionSpacing) {
                        // Numbers used to imply a 1-6 sequence that two unnumbered sections interrupted.
                        // The order is now simply most-used first, and the titles carry no false steps.
                        consoleSummary
                        sourceSettings
                        setupGuide
                        notificationSettings
                        telegramSettings
                        discordSettings
                        generalSettings
                        languageSettings
                        privacySettings
                    }
                    .padding(.bottom, TokenPilotDesign.Spacing.xl)
                }
            }
        }
        // Settings is rebuilt on every screen switch, so the scroll offset went back to the top
        // each time — past fourteen cards to get back to the one being edited. The offset lives
        // on the ViewModel (not published) and is restored on appear.
        .scrollPosition($scrollPosition)
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y
        } action: { _, offset in
            model.settingsScrollOffset = offset
        }
        .onAppear {
            model.refreshStoredCredentialPresence()
            if !showPendingCard(), selectedCategory == nil && model.settingsScrollOffset > 0 {
                scrollPosition.scrollTo(y: model.settingsScrollOffset)
            }
        }
        .onChange(of: model.pendingSettingsCard) { showPendingCard() }
        .onChange(of: selectedCategory) { showPendingCard() }
    }

    /// Cards are in the source category. Any other page would use the request up without showing it.
    @discardableResult
    private func showPendingCard() -> Bool {
        guard selectedCategory == nil || selectedCategory == .sources, let card = model.pendingSettingsCard else { return false }
        model.pendingSettingsCard = nil
        revealCount += 1
        scrollPosition.scrollTo(id: card, anchor: .top)
        return true
    }

    @ViewBuilder
    private func categoryContent(_ category: SettingsWindowCategory) -> some View {
        switch category {
        case .overview:
            consoleSummary
            setupGuide
        case .sources:
            sourceSettings
        case .alerts:
            notificationSettings
            telegramSettings
            discordSettings
        case .general:
            generalSettings
            languageSettings
        case .privacy:
            privacySettings
        }
    }

    private var consoleSummary: some View {
        GlassCard(padding: 13, surface: .cardElevated) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                TokenPilotSectionHeader(
                    title: model.t("Settings overview"),
                    systemImage: "slider.horizontal.3"
                ) {
                    if !isStandaloneWindow, let openWindow = model.onOpenSettingsWindow {
                        CockpitActionButton(
                            title: model.t("Open in Window"),
                            systemImage: "macwindow.badge.plus",
                            isCompact: true,
                            isGhost: true,
                            action: openWindow
                        )
                    }
                }

                HStack(alignment: .top, spacing: 0) {
                    compactSummaryColumn(
                        title: model.t("Source health"),
                        headline: "\(readyProviderCount)/\(sourceHealthProviderCount)",
                        detail: sourceHealthStatusLabel,
                        detailColor: (model.capacityRuntimeRecoveryRequired || attentionProviderCount > 0)
                            ? sourceHealthStatusColor
                            : palette.text(.secondary)
                    )

                    Rectangle()
                        .fill(palette.separatorColor.opacity(0.65))
                        .frame(width: 0.5)
                        .padding(.vertical, 2)

                    compactSummaryColumn(
                        title: model.t("Effective notification delivery"),
                        headline: "\(activeNotificationChannelCount)/3",
                        detail: hasEffectiveNotificationChannel ? model.t("Effective ON") : model.t("Effective OFF"),
                        detailColor: palette.text(.secondary)
                    )
                    .padding(.leading, 12)
                }

                if !isStandaloneWindow {
                    HStack(spacing: 6) {
                        quickJumpButton(title: model.t("Sources"), systemImage: "externaldrive", targetID: "settings-sources", expandKey: "source")
                        quickJumpButton(title: model.t("Notifications"), systemImage: "bell", targetID: "settings-alerts", expandKey: "notifications")
                        quickJumpButton(title: model.t("General"), systemImage: "gearshape", targetID: "settings-general", expandKey: "general")
                        quickJumpButton(title: model.t("Privacy"), systemImage: "lock.shield", targetID: "settings-privacy", expandKey: "privacy")
                    }
                }

                TokenPilotSeparator()

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                    consoleSummaryRow(
                        systemImage: "lock.shield",
                        title: model.t("Privacy and provider truth"),
                        detail: privacySummaryText,
                        status: model.settings.showMockDataWhenDisconnected ? model.t("Mock preview") : model.t("Live only"),
                        statusColor: model.settings.showMockDataWhenDisconnected ? palette.status(.warning) : palette.status(.trust)
                    )

                    privacyTruthChips
                }
            }
        }
    }

    private func quickJumpButton(
        title: String,
        systemImage: String,
        targetID: String,
        expandKey: String
    ) -> some View {
        Button {
            remembered(expandKey).wrappedValue = true
            withAnimation(.easeInOut(duration: 0.22)) {
                scrollPosition.scrollTo(id: targetID, anchor: .top)
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 9.5, weight: .semibold))
                    .accessibilityHidden(true)
                Text(title)
                    .font(TokenPilotDesign.Typography.micro)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(palette.text(.secondary))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity)
            .background(
                Capsule()
                    .fill(colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.04))
            )
            .overlay(
                Capsule()
                    .stroke(palette.borderColor().opacity(0.5), lineWidth: palette.borderWidth())
            )
        }
        .buttonStyle(.plain)
        .focusable()
    }

    private func compactSummaryColumn(
        title: String,
        headline: String,
        detail: String,
        detailColor: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(TokenPilotDesign.Typography.micro)
                .foregroundStyle(palette.text(.tertiary))
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.sm) {
                Text(headline)
                    .font(TokenPilotDesign.Typography.metric)
                    .monospacedDigit()
                    .foregroundStyle(palette.text(.primary))
                    .lineLimit(1)

                Text(detail)
                    .font(TokenPilotDesign.Typography.micro)
                    .foregroundStyle(detailColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(spokenSentences(headline, detail))
    }

    private var generalSettings: some View {
        DisclosureCard(
            remembered: remembered("general"),
            accessibilityLabel: model.t("Launch at login"),
            accessibilityValue: model.settings.launchAtLogin ? model.t("ON") : model.t("OFF")
        ) {
            DisclosureSummaryRow(
                title: model.t("General"),
                subtitle: generalSettingsSummaryText,
                status: model.settings.launchAtLogin ? model.t("ON") : model.t("OFF"),
                statusColor: model.settings.launchAtLogin ? TokenPilotDesign.calm : TokenPilotDesign.textSecondary,
                systemImage: "gearshape"
            )
        } content: {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                Toggle(model.t("Launch at login"), isOn: launchAtLoginBinding)
                Text(model.t("Starts TokenPilot automatically when you log in so usage stays monitored and alerts keep working without opening the app."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)

                TokenPilotSeparator()

                HStack(alignment: .firstTextBaseline) {
                    Text(model.t("Auto refresh"))
                        .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    Spacer(minLength: 8)
                    Picker(model.t("Refresh interval"), selection: $model.settings.refreshIntervalSeconds) {
                        ForEach(Self.refreshIntervalPresets) { preset in
                            Text(model.t(preset.labelKey)).tag(preset.seconds)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(maxWidth: 130)
                }
                Text(model.t("How often TokenPilot re-reads local sources while the menu bar app runs."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)

                TokenPilotSeparator()

                Toggle(model.t("Global shortcut"), isOn: $model.settings.menuBarHotkeyEnabled)
                if model.settings.menuBarHotkeyEnabled {
                    HStack(alignment: .firstTextBaseline) {
                        Text(model.t("Shortcut"))
                            .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                        Spacer(minLength: 8)
                        Picker(model.t("Shortcut"), selection: $model.settings.menuBarHotkeyPreset) {
                            ForEach(GlobalShortcutPreset.allCases) { preset in
                                Text(preset.displayLabel).tag(preset)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .frame(maxWidth: 130)
                    }
                }
                Text(
                    String(
                        format: model.t("Opens the TokenPilot popover from anywhere with %@."),
                        model.settings.menuBarHotkeyPreset.displayLabel
                    )
                )
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)

                TokenPilotSeparator()

                Text(model.t("Budget guardrails"))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                Text(model.t("Optional local token budgets per window. A budget of 0 disables that window. Reaching a budget never changes what a provider reports."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)

                budgetEditorRow(
                    title: model.t("Today"),
                    binding: budgetBinding(\.dailyTokens),
                    presets: [0, 100_000, 500_000, 2_000_000]
                )
                budgetEditorRow(
                    title: model.t("This week"),
                    binding: budgetBinding(\.weeklyTokens),
                    presets: [0, 1_000_000, 5_000_000, 20_000_000]
                )
                budgetEditorRow(
                    title: model.t("This month"),
                    binding: budgetBinding(\.monthlyTokens),
                    presets: [0, 5_000_000, 20_000_000, 100_000_000]
                )
                Stepper(
                    String(format: model.t("Alert at %d%% of a budget"), model.settings.budget.alertThresholdPercent),
                    value: budgetBinding(\.alertThresholdPercent),
                    in: 1...100,
                    step: 5
                )

                TokenPilotSeparator()

                HStack(alignment: .firstTextBaseline) {
                    Text(model.t("Display currency"))
                        .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    Spacer(minLength: 8)
                    Picker(model.t("Display currency"), selection: $model.settings.displayCurrency) {
                        ForEach(DisplayCurrency.allCases) { currency in
                            Text(currency.pickerLabel).tag(currency)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(maxWidth: 130)
                }
                Text(model.t("Estimated local costs convert from USD using built-in offline reference rates."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)

                TokenPilotSeparator()

                HStack(alignment: .firstTextBaseline) {
                    Text(model.t("Week starts on"))
                        .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    Spacer(minLength: 8)
                    Picker(model.t("Week starts on"), selection: $model.settings.weekStartDay) {
                        ForEach(WeekStartDay.allCases, id: \.self) { day in
                            Text(model.t(day.label)).tag(day)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .frame(maxWidth: 130)
                }
                Text(model.t("Sets the day that starts local weekly windows (weekly budget and weekly digest)."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)

                TokenPilotSeparator()

                HStack(alignment: .firstTextBaseline) {
                    Text(model.t("Version"))
                        .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    Spacer(minLength: 8)
                    Text(model.appVersionText)
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                }

                TokenPilotSeparator()

                Text(model.t("Settings backup"))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                Text(model.t("Export settings as JSON to move or back up your configuration. Credentials, chat IDs, webhooks, and API keys are never included; saved secrets stay in the Keychain."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)

                HStack(spacing: TokenPilotDesign.Spacing.sm) {
                    CockpitActionButton(
                        title: model.t("Export Settings…"),
                        systemImage: "square.and.arrow.up",
                        isCompact: true,
                        action: { model.exportSettings() }
                    )
                    CockpitActionButton(
                        title: model.t("Import Settings…"),
                        systemImage: "square.and.arrow.down",
                        isCompact: true,
                        action: { model.importSettings() }
                    )
                    Spacer()
                    CockpitActionButton(
                        title: model.t("Reset Settings"),
                        isDestructive: true,
                        isCompact: true,
                        action: { model.resetSettings() }
                    )
                }
            }
        }
        .id("settings-general")
    }

    private static let refreshIntervalPresets: [RefreshIntervalPreset] = [
        RefreshIntervalPreset(seconds: 30, labelKey: "30 sec"),
        RefreshIntervalPreset(seconds: 60, labelKey: "1 min"),
        RefreshIntervalPreset(seconds: 120, labelKey: "2 min"),
        RefreshIntervalPreset(seconds: 300, labelKey: "5 min"),
        RefreshIntervalPreset(seconds: 600, labelKey: "10 min"),
        RefreshIntervalPreset(seconds: 900, labelKey: "15 min")
    ]

    private struct RefreshIntervalPreset: Identifiable {
        let seconds: Int
        let labelKey: String
        var id: Int { seconds }
    }

    private var generalSettingsSummaryText: String {
        model.settings.launchAtLogin ? model.t("Starts when you log in") : model.t("Starts manually")
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { model.settings.launchAtLogin },
            set: { model.setLaunchAtLogin($0) }
        )
    }

    private func budgetBinding(_ keyPath: WritableKeyPath<BudgetGuardrailSettings, Int>) -> Binding<Int> {
        Binding(
            get: { model.settings.budget[keyPath: keyPath] },
            set: { newValue in
                var budget = model.settings.budget
                budget[keyPath: keyPath] = newValue
                model.settings.budget = budget
            }
        )
    }

    private func budgetEditorRow(
        title: String,
        binding: Binding<Int>,
        presets: [Int]
    ) -> some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
            HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.sm) {
                Text(title)
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    .foregroundStyle(TokenPilotDesign.textPrimary)

                Spacer(minLength: 0)

                Text(binding.wrappedValue == 0 ? model.t("Off") : "\(TokenPilotFormatters.compactNumber(binding.wrappedValue)) \(model.t("tok"))")
                    .font(TokenPilotDesign.Typography.metricSmall)
                    .monospacedDigit()
                    .foregroundStyle(binding.wrappedValue == 0 ? TokenPilotDesign.textTertiary : TokenPilotDesign.calm)

                TextField("0", value: binding, format: .number)
                    .textFieldStyle(.roundedBorder)
                    .font(TokenPilotDesign.Typography.metricSmall)
                    .monospacedDigit()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 96)
            }

            HStack(spacing: TokenPilotDesign.Spacing.xs) {
                ForEach(presets, id: \.self) { preset in
                    let isSelected = binding.wrappedValue == preset
                    CockpitActionButton(
                        title: preset == 0 ? model.t("Off") : TokenPilotFormatters.compactNumber(preset),
                        tint: isSelected ? TokenPilotDesign.calm : nil,
                        isProminent: isSelected,
                        isCompact: true,
                        action: { binding.wrappedValue = preset }
                    )
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func digestTime(hour: Int, minute: Int) -> Date {
        var components = DateComponents()
        components.hour = min(max(hour, 0), 23)
        components.minute = min(max(minute, 0), 59)
        return Calendar.current.date(from: components) ?? Date()
    }

    private var sourceSettings: some View {
        let enabledProviders = providerSetupOrder.filter { model.isProviderEnabled($0) }
        let disabledProviders = providerSetupOrder.filter { !model.isProviderEnabled($0) }
        return VStack(alignment: .leading, spacing: TokenPilotDesign.sectionSpacing) {
            sourceHealthDisclosure
            providerDiagnosticsDisclosure
                // A card reads its remembered state once, so one the user had closed stayed closed.
                .id(revealCount)
                .id("diagnostics")
            ForEach(enabledProviders) { provider in
                providerSetupCard(for: provider)
            }
            if !disabledProviders.isEmpty {
                CollapsibleSection(
                    title: model.t("Disabled providers"),
                    systemImage: "eye.slash",
                    badge: "\(disabledProviders.count)"
                ) {
                    ForEach(disabledProviders) { provider in
                        providerSetupCard(for: provider)
                    }
                }
            }
        }
        .id("settings-sources")
    }

    @ViewBuilder
    private func providerSetupCard(for provider: Provider) -> some View {
        switch provider {
        case .claude: claudeProviderSetup
        case .gemini: geminiProviderSetup
        case .deepseek: deepSeekProviderSetup
        case .xai: xAIProviderSetup
        case .codex: codexProviderSetup
        case .opencode: openCodeProviderSetup
        case .kiro: kiroProviderSetup
        case .commandcode: commandCodeProviderSetup
        case .jetbrains: jetbrainsProviderSetup
        case .minimax: minimaxProviderSetup
        case .zai: zaiProviderSetup
        case .openrouter: openRouterProviderSetup
        }
    }

    private var sourceHealthDisclosure: some View {
        DisclosureCard(
            initiallyExpanded: healthNeedsAttention,
            remembered: remembered("source"),
            accessibilityLabel: model.t("Source health"),
            accessibilityValue: sourceHealthSummaryText
        ) {
            DisclosureSummaryRow(
                title: model.t("Source Health"),
                subtitle: sourceHealthSummaryText,
                status: sourceHealthStatusLabel,
                statusColor: sourceHealthStatusColor,
                systemImage: "externaldrive.badge.checkmark"
            )
        } content: {
            // The three chips that opened this card repeated the header's subtitle word for word,
            // which the overview card above already says a third time.
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.section) {
                HStack(spacing: TokenPilotDesign.Spacing.sm) {
                    CockpitActionButton(
                        title: model.t("Auto-detect sources"),
                        systemImage: "sparkle.magnifyingglass",
                        tint: TokenPilotDesign.calm,
                        isProminent: true,
                        action: { Task { await model.checkAllConnections() } }
                    )
                    CockpitActionButton(
                        title: model.t("Refresh provider health"),
                        systemImage: "arrow.clockwise",
                        action: { Task { await model.refresh() } }
                    )
                }

                Text(model.t("Auto-detect checks local default metadata and user-selected files only. Diagnostics hide raw paths, raw events, prompts, responses, and secrets."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if model.capacityRuntimeRecoveryRequired {
                    runtimeRecoveryBanner
                }

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                    LazyVGrid(
                        columns: [GridItem(.flexible()), GridItem(.flexible())],
                        spacing: TokenPilotDesign.Spacing.md
                    ) {
                        ForEach(Provider.allCases) { provider in
                            providerToggle(provider)
                        }
                    }
                    Text(model.t("Choose providers shown on Overview. Turning one off skips refresh without deleting stored history."))
                        .font(TokenPilotDesign.Typography.explanation)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                }

                GlassCard(surface: .cardMuted) {
                    VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                        HStack(spacing: TokenPilotDesign.Spacing.md) {
                            Label(model.t("Menu bar layout"), systemImage: "menubar.rectangle")
                                .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                                .foregroundStyle(TokenPilotDesign.textSecondary)
                            Spacer(minLength: 0)
                            Text(
                                model.settings.menuBarDisplayStyle == .providerMetrics
                                    ? model.t("Providers")
                                    : model.t("Up to two providers can be shown")
                            )
                                .font(TokenPilotDesign.Typography.explanation)
                                .foregroundStyle(TokenPilotDesign.textSecondary)
                        }

                        // Provider usage pages count what is used; this app counted what is left.
                        // Both are right, and a bare number never said which one it was.
                        Picker(model.t("Show limits as"), selection: $model.settings.capacityPercentDisplay) {
                            Text(model.t("Remaining")).tag(CapacityPercentDisplay.remaining)
                            Text(model.t("Used")).tag(CapacityPercentDisplay.used)
                        }
                        .pickerStyle(.segmented)
                        .accessibilityLabel(model.t("Show limits as"))
                        Text(model.t("Applies to the menu bar and every limit in the popover. \"Used\" matches provider usage pages; colours still warn as a limit runs out."))
                            .font(TokenPilotDesign.Typography.explanation)
                            .foregroundStyle(TokenPilotDesign.textSecondary)

                        Picker(model.t("Menu bar layout"), selection: menuBarStyleBinding) {
                            Text(model.t("Detailed")).tag(MenuBarDisplayStyle.detailed)
                            Text(model.t("Compact")).tag(MenuBarDisplayStyle.compact)
                            Text(model.t("Icon only")).tag(MenuBarDisplayStyle.iconOnly)
                            Text(model.t("Provider metrics")).tag(MenuBarDisplayStyle.providerMetrics)
                        }
                        .pickerStyle(.menu)
                        .accessibilityLabel(model.t("Menu bar layout"))

                        if model.settings.menuBarDisplayStyle != .iconOnly &&
                            model.settings.menuBarDisplayStyle != .providerMetrics {
                            Picker(model.t("Menu bar metric"), selection: menuBarPrimaryMetricBinding) {
                                Text(model.t("Limit percent")).tag(MenuBarPrimaryMetric.remainingPercent)
                                Text(model.t("Today tokens")).tag(MenuBarPrimaryMetric.todayTokens)
                                Text(model.t("Today cost")).tag(MenuBarPrimaryMetric.todayCost)
                            }
                            .pickerStyle(.menu)
                            .accessibilityLabel(model.t("Menu bar metric"))
                            Text(model.t("What the primary provider's menu bar value shows. Today tokens/cost fall back to the limit percent when no local value exists."))
                                .font(TokenPilotDesign.Typography.explanation)
                                .foregroundStyle(TokenPilotDesign.textSecondary)
                        }
                        if model.settings.menuBarDisplayStyle != .iconOnly {
                            Picker(model.t("Menu bar providers"), selection: menuBarProviderGroupingBinding) {
                                Text(model.t("Combined item")).tag(MenuBarProviderGrouping.combined)
                                Text(model.t("Separate items")).tag(MenuBarProviderGrouping.separate)
                            }
                            .pickerStyle(.menu)
                            .accessibilityLabel(model.t("Menu bar providers"))
                        }

                        if model.settings.menuBarDisplayStyle != .iconOnly &&
                            model.settings.menuBarDisplayStyle != .providerMetrics {
                            Picker(model.t("Menu bar width"), selection: menuBarWidthLimitBinding) {
                                Text(model.t("Full")).tag(MenuBarWidthLimit.full)
                                Text(model.t("Standard")).tag(MenuBarWidthLimit.standard)
                                Text(model.t("Narrow")).tag(MenuBarWidthLimit.narrow)
                            }
                            .pickerStyle(.menu)
                            .accessibilityLabel(model.t("Menu bar width"))
                            Text(model.t("How much menu bar room the text may take. A narrower setting drops reset countdowns and window tags first, then the second reading — never part of a word."))
                                .font(TokenPilotDesign.Typography.explanation)
                                .foregroundStyle(TokenPilotDesign.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if model.settings.menuBarDisplayStyle == .providerMetrics {
                            Picker(model.t("Menu bar trend"), selection: menuBarTrendStyleBinding) {
                                Text(model.t("Trend line")).tag(MenuBarTrendStyle.sparkline)
                                Text(model.t("Limit bar")).tag(MenuBarTrendStyle.bar)
                                Text(model.t("No trend")).tag(MenuBarTrendStyle.off)
                            }
                            .pickerStyle(.menu)
                            .accessibilityLabel(model.t("Menu bar trend"))
                            Text(model.t("Trend line draws the stored limit history and the bar fills to the percent shown now; both follow Show limits as."))
                                .font(TokenPilotDesign.Typography.explanation)
                                .foregroundStyle(TokenPilotDesign.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)

                            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
                                Text(model.t("Menu bar providers"))
                                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                                    .foregroundStyle(TokenPilotDesign.textSecondary)
                                ForEach(Provider.allCases) { provider in
                                    Toggle(isOn: menuBarMetricProviderBinding(for: provider)) {
                                        HStack {
                                            Text(model.providerDisplayName(provider))
                                            Spacer(minLength: 0)
                                            Text(model.t("Show in menu bar"))
                                                .font(TokenPilotDesign.Typography.explanation)
                                                .foregroundStyle(TokenPilotDesign.textSecondary)
                                        }
                                    }
                                    .disabled(!model.isProviderEnabled(provider))
                                }
                            }

                        }

                        if model.settings.menuBarProviderGrouping == .separate &&
                            model.settings.menuBarDisplayStyle != .iconOnly {
                            Text(
                                model.settings.menuBarDisplayStyle == .providerMetrics
                                    ? model.t("Each selected provider gets its own menu bar item.")
                                    : model.t("The primary and secondary providers get their own menu bar items.")
                            )
                                .font(TokenPilotDesign.Typography.explanation)
                                .foregroundStyle(TokenPilotDesign.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Picker(model.t("Primary provider"), selection: menuBarTargetBinding) {
                            Text(model.t("Highest risk")).tag(Optional<Provider>.none)
                            ForEach(Provider.allCases) { provider in
                                Text(model.providerDisplayName(provider))
                                    .tag(Optional(provider))
                                    .disabled(!model.isProviderEnabled(provider))
                            }
                        }
                        .pickerStyle(.menu)
                        .accessibilityLabel(model.t("Primary provider"))

                        if model.settings.menuBarDisplayStyle != .iconOnly &&
                            model.settings.menuBarDisplayStyle != .providerMetrics {
                            Toggle(model.t("Show secondary provider"), isOn: menuBarShowsSecondaryBinding)
                                .disabled(!hasAvailableSecondaryProvider)

                            if model.settings.menuBarShowsSecondaryProvider {
                                Picker(model.t("Secondary provider"), selection: menuBarSecondaryTargetBinding) {
                                    Text(model.t("Select provider")).tag(Optional<Provider>.none)
                                    ForEach(Provider.allCases) { provider in
                                        Text(model.providerDisplayName(provider))
                                            .tag(Optional(provider))
                                            .disabled(
                                                provider == model.settings.menuBarDisplayTarget ||
                                                !model.isProviderEnabled(provider)
                                            )
                                    }
                                }
                                .pickerStyle(.menu)
                                .accessibilityLabel(model.t("Secondary provider"))
                            }
                        }

                        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xxs) {
                            Text(model.t("Menu bar reflects saved source data and does not refresh providers."))
                            if model.settings.menuBarDisplayStyle == .providerMetrics {
                                Text(model.t("Provider metrics matches simple provider/value blocks."))
                            }
                        }
                        .font(TokenPilotDesign.Typography.explanation)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                        if model.settings.menuBarDisplayStyle == .providerMetrics {
                            Text(model.t("Markers: E experimental · M manual · S stale · — no value yet"))
                                .font(TokenPilotDesign.Typography.explanation)
                                .foregroundStyle(TokenPilotDesign.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        // The label in the text face, the preview in the menu bar's own monospaced one;
                        // both in the metric face spread "현재 메뉴 막대:" out like a typewriter.
                        HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.xs) {
                            Text("\(model.t("Current menu bar")):")
                                .font(TokenPilotDesign.Typography.caption)
                            Text(model.menuBarPreviewText)
                                .font(TokenPilotDesign.Typography.metricSmall)
                        }
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                        .lineLimit(1)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(model.menuBarAccessibilityLabel)
                    }
                }
            }
        }
    }

    private var providerDiagnosticsDisclosure: some View {
        DisclosureCard(
            initiallyExpanded: healthNeedsAttention,
            remembered: remembered("diagnostics"),
            accessibilityLabel: model.t("Provider Diagnostics"),
            accessibilityValue: providerDiagnosticsSummaryText
        ) {
            DisclosureSummaryRow(
                title: model.t("Provider Diagnostics"),
                subtitle: providerDiagnosticsSummaryText,
                status: providerDiagnosticsStatusLabel,
                statusColor: providerDiagnosticsStatusColor,
                systemImage: "stethoscope"
            )
        } content: {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                Text(model.t("Diagnostics summarize source health without showing raw local paths, raw events, prompts, responses, cookies, credentials, or tokens."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                IngestionDiagnosticsPanel(model: model)

                if !model.capacityRefreshErrors.isEmpty {
                    capacityRefreshNotes
                }

                // A turned-off provider has nothing to diagnose; nine of them at five lines each
                // ("Confidence: Low", "Detected paths: 0/0") buried the one that needed attention.
                ForEach(model.providerDiagnostics.filter { $0.status != .disabled }) { diagnostic in
                    providerDiagnosticRow(diagnostic)
                }

                let turnedOff = model.providerDiagnostics.filter { $0.status == .disabled }
                if !turnedOff.isEmpty {
                    Text("\(model.t("Turned off, skipped on refresh")): \(turnedOff.map { model.providerDisplayName($0.provider) }.joined(separator: ", "))")
                        .font(TokenPilotDesign.Typography.explanation)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                TokenPilotSeparator()

                Text(model.t("Provider service status"))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                Text(model.t("Official status pages, refreshed with a check. May be delayed; local source health is above."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)

                ForEach(statusPageProviders, id: \.self) { provider in
                    providerStatusRow(provider)
                }

                CockpitActionButton(
                    title: model.t("Check all providers"),
                    systemImage: "stethoscope",
                    tint: TokenPilotDesign.calm,
                    isProminent: true,
                    action: { Task { await model.checkAllConnections() } }
                )
            }
        }
    }

    private var claudeProviderSetup: some View {
        providerSetupDisclosure(provider: .claude, title: model.t("Claude Code")) {
            Text(model.t("Claude status source"))
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            HStack {
                sourceSelectionBadge(isSelected: !model.settings.claudeStatusFilePath.isEmpty)
                Spacer(minLength: 0)
                Button(model.t("Choose…")) { model.chooseClaudeStatusFile() }
            }
            Text(model.t("Raw local paths stay hidden. Choose again to replace the saved source bookmark."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            TokenPilotSeparator()
            Text(model.t("Install statusline bridge"))
                .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                .foregroundStyle(TokenPilotDesign.textSecondary)
            Text(model.t("Claude Code only reports 5-hour and weekly limits through a statusLine command. Copy this script and run it once in Terminal to write the metadata TokenPilot reads."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(model.t("An existing status line is preserved: the bridge records the payload, then runs your original command."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            StatuslineBridgeInstallCard(target: .claude, snippet: claudeStatuslineSnippet, model: model)
            CockpitActionButton(
                title: model.t("Check Connection"),
                systemImage: "checkmark.circle",
                action: { Task { await model.checkConnection(.claude) } }
            )
            .accessibilityLabel("\(model.providerDisplayName(.claude)), \(model.t("Check Connection"))")
            sourceGrantRow(.claude)
            credentialLookup {
                TokenPilotSeparator()
                Text(model.t("Experimental server usage"))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                Toggle(model.t("Read Claude usage from the official OAuth usage API"), isOn: claudeUsageProbeBinding)
                Text(model.t("EXPERIMENTAL · UNOFFICIAL · Reads only the access token from the local Claude credentials file, keeps it in memory for one request, and never reads the refresh token."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var geminiProviderSetup: some View {
        providerSetupDisclosure(provider: .gemini, title: model.t("Antigravity CLI")) {
            Text(model.t("Antigravity telemetry source"))
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            HStack {
                sourceSelectionBadge(isSelected: !model.settings.geminiTelemetryLogPath.isEmpty)
                Spacer(minLength: 0)
                Button(model.t("Choose…")) { model.chooseGeminiTelemetrySource() }
            }
            Text(model.t("Select statusline JSON, legacy telemetry, or a session folder. Raw local paths stay hidden after selection."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            // Labelled, and written the same way on every control: the row was bare numbers
            // ("1,000 1,500 2,000 Custom: 1000") with nothing saying they were a daily request limit.
            Text(model.t("Daily request limit"))
                .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                .foregroundStyle(TokenPilotDesign.textSecondary)
            HStack {
                ForEach([1000, 1500, 2000], id: \.self) { cap in
                    CockpitActionButton(
                        title: cap.formatted(),
                        tint: model.settings.geminiDailyRequestCap == cap ? TokenPilotDesign.calm : nil,
                        isProminent: model.settings.geminiDailyRequestCap == cap,
                        isCompact: true
                    ) {
                        model.settings.geminiDailyRequestCap = cap
                    }
                }
                Stepper(String(format: model.t("Custom: %@"), model.settings.geminiDailyRequestCap.formatted()), value: $model.settings.geminiDailyRequestCap, in: 1...20_000, step: 100)
                    .monospacedDigit()
            }
            StatuslineBridgeInstallCard(target: .antigravity, snippet: geminiSettingsSnippet, model: model)
            CockpitActionButton(
                title: model.t("Check Connection"),
                systemImage: "checkmark.circle",
                action: { Task { await model.checkConnection(.gemini) } }
            )
            .accessibilityLabel("\(model.providerDisplayName(.gemini)), \(model.t("Check Connection"))")
        }
    }

    private var deepSeekProviderSetup: some View {
        providerSetupDisclosure(provider: .deepseek, title: model.t("DeepSeek")) {
            HStack {
                StatusBadge(
                    label: model.hasSavedDeepSeekAPIKey ? model.t("API key saved") : model.t("API key required"),
                    color: model.hasSavedDeepSeekAPIKey ? TokenPilotDesign.calm : TokenPilotDesign.warning
                )
                Spacer(minLength: 0)
                Text(model.t("Official balance API"))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
            }
            SecureField(model.hasSavedDeepSeekAPIKey ? model.t("Saved API key hidden") : model.t("DeepSeek API Key"), text: $model.deepSeekAPIKeyInput)
                .textFieldStyle(.roundedBorder)
            Text(model.t("TokenPilot stores only its own DeepSeek API key Keychain item and calls the official /user/balance endpoint."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            HStack {
                CockpitActionButton(title: model.t("Save API Key"), tint: TokenPilotDesign.calm, isProminent: true, isCompact: true) {
                    model.saveDeepSeekAPIKey()
                }
                Button(model.t("Delete API Key"), role: .destructive) {
                    model.deleteDeepSeekAPIKey()
                }
                .buttonStyle(CockpitPillButtonStyle(isDestructive: true, isCompact: true))
                .disabled(!model.hasSavedDeepSeekAPIKey)
                CockpitActionButton(title: model.t("Check Connection"), isCompact: true) {
                    Task { await model.checkConnection(.deepseek) }
                }
                .accessibilityLabel("\(model.providerDisplayName(.deepseek)), \(model.t("Check Connection"))")
            }
            TokenPilotSeparator()
            Text(model.t("Manual DeepSeek balance fallback"))
                .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                .foregroundStyle(TokenPilotDesign.textSecondary)
            Toggle(model.t("Use Manual DeepSeek Balance"), isOn: $model.settings.deepSeekBalance.manualFallbackEnabled)
            HStack {
                TextField(model.t("Balance"), text: $model.settings.deepSeekBalance.manualBalanceText)
                    .textFieldStyle(.roundedBorder)
                TextField(model.t("Currency"), text: $model.settings.deepSeekBalance.manualCurrency)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 90)
                Button(model.t("Mark Balance Now")) {
                    model.settings.deepSeekBalance.manualCapturedAt = Date()
                }
            }
            Stepper(
                String(format: model.t("Low balance alert: %.2f"), NSDecimalNumber(decimal: model.settings.deepSeekBalance.lowBalanceThreshold).doubleValue),
                value: Binding(
                    get: { NSDecimalNumber(decimal: model.settings.deepSeekBalance.lowBalanceThreshold).doubleValue },
                    set: { model.settings.deepSeekBalance.lowBalanceThreshold = Decimal(max($0, 0)) }
                ),
                in: 0...10_000,
                step: 1
            )
        }
    }

    private var xAIProviderSetup: some View {
        providerSetupDisclosure(provider: .xai, title: model.t("Grok Build")) {
            HStack(spacing: TokenPilotDesign.Spacing.md) {
                Toggle(
                    model.t("Enable Grok Build"),
                    isOn: Binding(
                        get: { model.isProviderEnabled(.xai) },
                        set: { model.setProvider(.xai, isEnabled: $0) }
                    )
                )
                Spacer(minLength: 0)
                StatusBadge(
                    label: model.sourceStatusText(.xai),
                    color: model.sourceStatusColor(.xai)
                )
            }

            HStack {
                Text(model.t("Grok Build source"))
                Spacer(minLength: 0)
                Text(model.t("Local context metadata"))
                    .foregroundStyle(TokenPilotDesign.textSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(model.t("Grok Build source"))
            .accessibilityValue(model.t("Local context metadata"))

            Text(model.t("The local context source reads only ~/.grok/sessions/**/signals.json metadata. It never reads auth.json, OAuth tokens, prompts, or responses."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Text(model.sourceDetailText(.xai))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            CockpitActionButton(title: model.t("Check Connection"), isCompact: true) {
                Task { await model.checkConnection(.xai) }
            }
            .accessibilityLabel("\(model.providerDisplayName(.xai)), \(model.t("Check Connection"))")
            sourceGrantRow(.xai)

            credentialLookup {
                TokenPilotSeparator()

                Text(model.t("Experimental OAuth weekly usage"))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                Toggle(
                    model.t("Use experimental Grok OAuth weekly usage"),
                    isOn: Binding(
                        get: { model.isExperimentalOAuthWeeklyConsentEnabled },
                        set: { enabled in
                            Task { await model.setExperimentalOAuthWeeklyConsent(enabled) }
                        }
                    )
                )
                .accessibilityHint(model.t("Default off. Reads the fixed local Grok CLI auth descriptor only after explicit consent."))
                Text(model.t("EXPERIMENTAL / UNOFFICIAL: After explicit consent, reads only the selected access token and expiry from ~/.grok/auth.json for one weekly billing request. The token stays in memory and is never displayed, logged, stored, diagnosed, or exported."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.warning)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Text(model.experimentalOAuthWeeklyStatusText)
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                    Spacer(minLength: 0)
                    Text(model.experimentalOAuthWeeklyActionText)
                        .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                }
                .accessibilityElement(children: .combine)
                CockpitActionButton(title: model.t("Refresh OAuth weekly usage"), isCompact: true, isDisabled: !model.isExperimentalOAuthWeeklyConsentEnabled) {
                    Task { await model.refresh(reason: .manual) }
                }
            }
            TokenPilotSeparator()

            Text(model.t("Manual weekly limit"))
                .font(TokenPilotDesign.Typography.caption.weight(.semibold))
            Text(model.t("Grok has no public weekly-limit API and TokenPilot never reuses Grok login sessions the way Orca does for Claude/Codex. Enter the Weekly limit value you see in Grok (for example 64%). Menu bar shows that exact remaining percentage with a MANUAL marker."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Toggle(model.t("Use Manual Weekly Limit Snapshot"), isOn: $model.settings.xAI.weeklySnapshotEnabled)
            Stepper(
                String(format: model.t("Weekly remaining: %d%%"), model.settings.xAI.weeklyRemainingPercent),
                value: $model.settings.xAI.weeklyRemainingPercent,
                in: 0...100
            )
            TextField(model.t("Reset note"), text: $model.settings.xAI.weeklyResetText)
                .textFieldStyle(.roundedBorder)
            HStack {
                Button(model.t("Mark Weekly Snapshot Now")) { model.markGrokWeeklySnapshotNow() }
                if let capturedAt = model.settings.xAI.weeklySnapshotCapturedAt {
                    Text("\(model.t("Captured")): \(TokenPilotFormatters.clock(capturedAt, language: model.settings.localization.language))")
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                }
            }
            Text(model.t("When enabled, menu bar prefers this weekly remaining value over local context usage (GROK CTX)."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            credentialLookup {
                TokenPilotSeparator()
                Text(model.t("Experimental plan label"))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                Toggle(model.t("Show Grok plan label from the CLI settings API"), isOn: grokTierProbeBinding)
                Text(model.t("EXPERIMENTAL · UNOFFICIAL · Reads only the access token from the local Grok auth file, keeps it in memory for one request, and never reads the refresh token."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Lookups that rely on another tool's sign-in. The sandboxed build does not have them.
    @ViewBuilder
    private func credentialLookup(@ViewBuilder _ content: () -> some View) -> some View {
        if !model.isSandboxedRuntime {
            content()
        }
    }

    private var openCodeProviderSetup: some View {
        providerSetupDisclosure(provider: .opencode, title: model.t("opencode")) {
            Text(model.t("Local session store"))
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            Text(model.t("opencode is detected automatically from its local session database. No API key, token, or file selection is required."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            credentialLookup {
                Text(model.t("Token counts and cost come from opencode's own per-message records, so they are measured rather than estimated. They are local activity, not plan limits; opencode Go plan limits come only from the usage API below."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(model.t("The database is opened read-only so a running opencode session is never blocked, and credential tables are never read."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            credentialLookup {
                TokenPilotSeparator()
                Text(model.t("Provider-reported usage limits"))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                Text(model.t("opencode Go exposes an official usage API. Enabling it reads your remaining plan usage (rolling 5h, weekly, monthly) with one authenticated request per refresh."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Toggle(model.t("Read opencode Go usage from the official usage API"), isOn: openCodeRateLimitBinding)
                Text(model.t("Default off. When enabled, one authenticated request per refresh reads rolling, weekly, and monthly usage percentages from opencode.ai; today the probe reports only what the API returns."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.warning)
                    .fixedSize(horizontal: false, vertical: true)
                Text(model.t("Only the plan API key is read for that request; it is never logged, saved, diagnosed, or exported."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            CockpitActionButton(title: model.t("Check Connection"), isCompact: true) {
                Task { await model.checkConnection(.opencode) }
            }
            .accessibilityLabel("\(model.providerDisplayName(.opencode)), \(model.t("Check Connection"))")
            sourceGrantRow(.opencode)
        }
    }

    private var kiroProviderSetup: some View {
        providerSetupDisclosure(provider: .kiro, title: model.t("Kiro")) {
            Text(model.t("Local session store"))
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            Text(model.t("Kiro is detected automatically from its local session files. No API key, token, or file selection is required."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(model.t("Kiro meters usage in credits, not tokens, and also reports a context-window percentage. TokenPilot shows credits as credits and does not estimate token counts from transcript text."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(model.t("Credits are local activity, not provider quota, and are never shown as currency."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            credentialLookup {
                TokenPilotSeparator()
                Text(model.t("Provider-reported usage limits"))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                Toggle(model.t("Read stored Kiro token to fetch usage limits"), isOn: kiroUsageLimitsBinding)
                Text(model.t("Calls Kiro's official usage-limits API to show remaining quota. TokenPilot reads only the stored access token and profile ID for one request; the token is never logged, saved, diagnosed, or exported, and the refresh token is never read."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(model.t("Default off. If the stored token has expired, sign in to Kiro again and refresh."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
            CockpitActionButton(title: model.t("Check Connection"), isCompact: true) {
                Task { await model.checkConnection(.kiro) }
            }
            .accessibilityLabel("\(model.providerDisplayName(.kiro)), \(model.t("Check Connection"))")
            sourceGrantRow(.kiro)
        }
    }

    /// Source-folder grant row for the file-backed providers.
    ///
    /// Outside the sandbox this is only needed for a non-standard install location, so it stays
    /// quiet. In a sandboxed build the provider cannot read anything without it, so the copy says so.
    @ViewBuilder
    private func sourceGrantRow(_ provider: Provider) -> some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
            TokenPilotSeparator()
            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                CockpitActionButton(title: model.t("Choose Folder…"), isCompact: true) {
                    model.chooseProviderSourceFolder(provider)
                }
                .accessibilityLabel("\(model.providerDisplayName(provider)), \(model.t("Choose Folder…"))")
                if let folder = model.grantedSourceFolderName(provider) {
                    Text(folder)
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Button(model.t("Reset")) { model.clearProviderSourceFolder(provider) }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("\(model.providerDisplayName(provider)), \(model.t("Reset"))")
                }
                Spacer(minLength: 0)
            }
            Text(
                model.requiresSourceGrants
                    ? model.t("This build is sandboxed, so it only reads folders you grant. Choose this provider's folder once to start monitoring it.")
                    : model.t("Only needed if this provider stores its data somewhere other than the default folder.")
            )
            .font(TokenPilotDesign.Typography.explanation)
            .foregroundStyle(model.requiresSourceGrants ? TokenPilotDesign.warning : TokenPilotDesign.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var commandCodeProviderSetup: some View {
        providerSetupDisclosure(provider: .commandcode, title: model.t("Command Code")) {
            Text(model.t("Local session store"))
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            Text(model.t("Command Code is detected automatically from its local session transcripts. No API key, token, or file selection is required."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(model.t("Transcripts record exact tokens and cost per turn, so those numbers are measured, not estimated. Project names come from the session folder only."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(model.t("Command Code meters plans in dollars over rolling 5-hour and 7-day windows, but publishes those meters only in its own /usage view. TokenPilot shows local spend as activity and never as remaining quota."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.warning)
                .fixedSize(horizontal: false, vertical: true)
            CockpitActionButton(title: model.t("Check Connection"), isCompact: true) {
                Task { await model.checkConnection(.commandcode) }
            }
            .accessibilityLabel("\(model.providerDisplayName(.commandcode)), \(model.t("Check Connection"))")
            sourceGrantRow(.commandcode)
        }
    }

    private var codexProviderSetup: some View {
        providerSetupDisclosure(provider: .codex, title: model.t("Codex")) {
            credentialLookup {
                Text(model.t("Experimental Codex limit hints"))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                Toggle(model.t("Use experimental Codex limit hints"), isOn: $model.settings.codexManual.webConnectorEnabled)
                Text(model.t("Experimental connector asks the local Codex CLI app-server for account/rateLimits/read. It never reads, stores, displays, or exports Codex access tokens."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                Text(model.t("Codex limit hints are experimental and may break if the Codex CLI changes. They are not guaranteed official quota."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.warning)
                TokenPilotSeparator()
            }
            Text(model.t("Manual Codex limit snapshot"))
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            Toggle(model.t("Use Manual Limit Snapshot"), isOn: $model.settings.codexManual.webSnapshotEnabled)
            Text(model.t("Enter manual values you observed. TokenPilot stores only numbers and notes, not cookies, login tokens, or raw account pages."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            Stepper(String(format: model.t("Manual today tokens: %d"), model.settings.codexManual.webTodayTokens), value: $model.settings.codexManual.webTodayTokens, in: 0...100_000_000, step: 1_000)
            HStack {
                Button(model.t("Mark Manual Snapshot Now")) { model.markCodexWebSnapshotNow() }
                if let capturedAt = model.settings.codexManual.webSnapshotCapturedAt {
                    Text("\(model.t("Captured")): \(TokenPilotFormatters.clock(capturedAt, language: model.settings.localization.language))")
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                }
            }
            TokenPilotSeparator()
            TextField(model.t("Plan label"), text: $model.settings.codexManual.planLabel)
                .textFieldStyle(.roundedBorder)
            Stepper(String(format: model.t("5h usage: %d%%"), model.settings.codexManual.fiveHourUsagePercentage), value: $model.settings.codexManual.fiveHourUsagePercentage, in: 0...100)
            Stepper(String(format: model.t("Weekly usage: %d%%"), model.settings.codexManual.weeklyUsagePercentage), value: $model.settings.codexManual.weeklyUsagePercentage, in: 0...100)
            TextField(model.t("Reset time"), text: $model.settings.codexManual.resetTimeText)
                .textFieldStyle(.roundedBorder)
            TextField(model.t("Notes"), text: $model.settings.codexManual.notes)
                .textFieldStyle(.roundedBorder)
            Text(model.t("Pasted /status output (cleared after parse)"))
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            TextEditor(text: $model.settings.codexManual.pastedStatusOutput)
                .font(.system(size: 12, design: .monospaced))
                .frame(height: 90)
                .scrollContentBackground(.hidden)
                .background(TokenPilotDesign.surface(.cardMuted))
                .clipShape(RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.card, style: .continuous))
            HStack {
                Button(model.t("Paste Status")) { model.pasteCodexStatusFromClipboard() }
                Button(model.t("Parse Status")) { model.parseCodexStatus() }
                Text("\(model.t("Confidence")): \(model.settings.codexManual.confidence.localizedLabel(language: model.settings.localization.language))")
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
            }
            Text(model.t("Parsed status remains manual or estimated unless the source is provider-reported and fresh."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            CockpitActionButton(title: model.t("Check Connection"), isCompact: true) {
                Task { await model.checkConnection(.codex) }
            }
            .accessibilityLabel("\(model.providerDisplayName(.codex)), \(model.t("Check Connection"))")
            sourceGrantRow(.codex)
            credentialLookup {
                TokenPilotSeparator()
                Text(model.t("Experimental server usage"))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                Toggle(model.t("Read Codex usage from the ChatGPT backend API"), isOn: codexUsageProbeBinding)
                Text(model.t("EXPERIMENTAL · UNOFFICIAL · Reads only the access token from the local Codex auth file, keeps it in memory for one request, and never reads the refresh token."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var jetbrainsProviderSetup: some View {
        providerSetupDisclosure(provider: .jetbrains, title: model.t("JetBrains AI Assistant")) {
            Text(model.t("Reads the JetBrains IDE quota cache (AIAssistantQuotaManager2.xml) with no credentials."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            Text(model.t("Shows the local AI Assistant quota from your latest JetBrains IDE session. No account or API key is needed."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            CockpitActionButton(title: model.t("Check Connection"), isCompact: true) {
                Task { await model.checkConnection(.jetbrains) }
            }
            .accessibilityLabel("\(model.providerDisplayName(.jetbrains)), \(model.t("Check Connection"))")
            sourceGrantRow(.jetbrains)
        }
    }

    private var minimaxProviderSetup: some View {
        providerSetupDisclosure(provider: .minimax, title: model.t("MiniMax")) {
            Text(model.t("Official Token Plan API"))
                .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                .foregroundStyle(TokenPilotDesign.textSecondary)
            SecureField(model.hasSavedMinimaxAPIKey ? model.t("Saved API key hidden") : model.t("MiniMax API Key"), text: $model.minimaxAPIKeyInput)
                .textFieldStyle(.roundedBorder)
            Text(model.t("TokenPilot stores only its own MiniMax API key Keychain item and calls the official /v1/token_plan/remains endpoint."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            HStack {
                CockpitActionButton(title: model.t("Save API Key"), tint: TokenPilotDesign.calm, isProminent: true, isCompact: true) {
                    model.saveAPIKey(for: .minimax)
                }
                Button(model.t("Delete API Key"), role: .destructive) {
                    model.deleteAPIKey(for: .minimax)
                }
                .buttonStyle(CockpitPillButtonStyle(isDestructive: true, isCompact: true))
                .disabled(!model.hasSavedMinimaxAPIKey)
                CockpitActionButton(title: model.t("Check Connection"), isCompact: true) {
                    Task { await model.checkConnection(.minimax) }
                }
                .accessibilityLabel("\(model.providerDisplayName(.minimax)), \(model.t("Check Connection"))")
            }
        }
    }

    private var zaiProviderSetup: some View {
        providerSetupDisclosure(provider: .zai, title: model.t("Z.ai")) {
            Text(model.t("Official GLM plan usage API"))
                .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                .foregroundStyle(TokenPilotDesign.textSecondary)
            SecureField(model.hasSavedZAIAPIKey ? model.t("Saved API key hidden") : model.t("Z.ai API Key"), text: $model.zaiAPIKeyInput)
                .textFieldStyle(.roundedBorder)
            Text(model.t("TokenPilot stores only its own Z.ai API key Keychain item and calls the official usage quota endpoint."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            HStack {
                CockpitActionButton(title: model.t("Save API Key"), tint: TokenPilotDesign.calm, isProminent: true, isCompact: true) {
                    model.saveAPIKey(for: .zai)
                }
                Button(model.t("Delete API Key"), role: .destructive) {
                    model.deleteAPIKey(for: .zai)
                }
                .buttonStyle(CockpitPillButtonStyle(isDestructive: true, isCompact: true))
                .disabled(!model.hasSavedZAIAPIKey)
                CockpitActionButton(title: model.t("Check Connection"), isCompact: true) {
                    Task { await model.checkConnection(.zai) }
                }
                .accessibilityLabel("\(model.providerDisplayName(.zai)), \(model.t("Check Connection"))")
            }
        }
    }

    private var openRouterProviderSetup: some View {
        providerSetupDisclosure(provider: .openrouter, title: model.t("OpenRouter")) {
            Text(model.t("Official credits API"))
                .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                .foregroundStyle(TokenPilotDesign.textSecondary)
            SecureField(model.hasSavedOpenRouterAPIKey ? model.t("Saved API key hidden") : model.t("OpenRouter API Key"), text: $model.openrouterAPIKeyInput)
                .textFieldStyle(.roundedBorder)
            Text(model.t("TokenPilot stores only its own OpenRouter API key Keychain item and calls the official /api/v1/credits endpoint."))
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            HStack {
                CockpitActionButton(title: model.t("Save API Key"), tint: TokenPilotDesign.calm, isProminent: true, isCompact: true) {
                    model.saveAPIKey(for: .openrouter)
                }
                Button(model.t("Delete API Key"), role: .destructive) {
                    model.deleteAPIKey(for: .openrouter)
                }
                .buttonStyle(CockpitPillButtonStyle(isDestructive: true, isCompact: true))
                .disabled(!model.hasSavedOpenRouterAPIKey)
                CockpitActionButton(title: model.t("Check Connection"), isCompact: true) {
                    Task { await model.checkConnection(.openrouter) }
                }
                .accessibilityLabel("\(model.providerDisplayName(.openrouter)), \(model.t("Check Connection"))")
            }
        }
    }

    private var notificationSettings: some View {
        DisclosureCard(
            initiallyExpanded: model.settings.notificationPermissionStatus == .denied,
            remembered: remembered("notifications"),
            accessibilityLabel: model.t("Notifications"),
            accessibilityValue: notificationSummaryText
        ) {
            DisclosureSummaryRow(
                title: model.t("Notifications"),
                subtitle: notificationSummaryText,
                status: hasEffectiveNotificationChannel ? model.t("Effective ON") : model.t("Effective OFF"),
                statusColor: hasEffectiveNotificationChannel ? TokenPilotDesign.calm : TokenPilotDesign.textSecondary,
                systemImage: "bell"
            )
        } content: {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.section) {
                notificationEffectiveSummary

                Toggle(model.t("Global notifications"), isOn: $model.settings.globalNotificationsEnabled)
                Toggle(model.t("macOS notifications"), isOn: $model.settings.macOSNotificationsEnabled)
                    .disabled(!model.settings.globalNotificationsEnabled)
                Toggle(model.t("Weekly digest"), isOn: $model.settings.weeklyDigestEnabled)
                    .disabled(!model.settings.globalNotificationsEnabled || !model.settings.macOSNotificationsEnabled)
                Text(model.t("Summarizes this week's local usage on the week-start day at the chosen time while TokenPilot is running."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                HStack(alignment: .firstTextBaseline) {
                    Text(model.t("Weekly digest time"))
                        .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    Spacer(minLength: 8)
                    DatePicker(
                        model.t("Weekly digest time"),
                        selection: Binding(
                            get: { digestTime(hour: model.settings.weeklyDigestHour, minute: model.settings.weeklyDigestMinute) },
                            set: { newDate in
                                let components = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                                model.settings.weeklyDigestHour = components.hour ?? 9
                                model.settings.weeklyDigestMinute = components.minute ?? 0
                            }
                        ),
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                    .frame(maxWidth: 110)
                }
                .disabled(!model.settings.weeklyDigestEnabled || !model.settings.globalNotificationsEnabled || !model.settings.macOSNotificationsEnabled)
                Toggle(model.t("Daily digest"), isOn: $model.settings.dailyDigestEnabled)
                    .disabled(!model.settings.globalNotificationsEnabled || !model.settings.macOSNotificationsEnabled)
                Text(model.t("Summarizes today's local usage each day at the chosen time while TokenPilot is running."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                HStack(alignment: .firstTextBaseline) {
                    Text(model.t("Daily digest time"))
                        .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    Spacer(minLength: 8)
                    DatePicker(
                        model.t("Daily digest time"),
                        selection: Binding(
                            get: { digestTime(hour: model.settings.dailyDigestHour, minute: model.settings.dailyDigestMinute) },
                            set: { newDate in
                                let components = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                                model.settings.dailyDigestHour = components.hour ?? 18
                                model.settings.dailyDigestMinute = components.minute ?? 0
                            }
                        ),
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                    .frame(maxWidth: 110)
                }
                .disabled(!model.settings.dailyDigestEnabled || !model.settings.globalNotificationsEnabled || !model.settings.macOSNotificationsEnabled)
                Toggle(model.t("Telegram notifications"), isOn: $model.settings.telegramNotificationsEnabled)
                    .disabled(!model.settings.globalNotificationsEnabled)
                Toggle(model.t("Discord notifications"), isOn: $model.settings.discordNotificationsEnabled)
                    .disabled(!model.settings.globalNotificationsEnabled)

                Text(model.t("Global OFF disables every channel. Channel OFF disables matching alert-rule delivery controls."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack {
                    Button(model.t("Request Notification Permission")) { Task { await model.requestNotificationPermission() } }
                        .disabled(!model.settings.globalNotificationsEnabled)
                    Button(model.t("Send Test Notification")) { Task { await model.sendTestNotification() } }
                        .disabled(!hasEffectiveNotificationChannel)
                    Spacer()
                    Text("\(model.t("Permission")): \(model.settings.notificationPermissionStatus.localizedLabel(language: model.settings.localization.language))")
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                }
                if model.settings.notificationPermissionStatus == .denied {
                    Text(model.t("Permission denied. Enable notifications in macOS Settings > Notifications."))
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(TokenPilotDesign.warning)
                }

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                    Text(model.t("Provider/window alert rules"))
                        .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                    ForEach(model.capacityAlertRows) { row in
                        CapacityAlertRuleRow(row: row, model: model)
                    }
                }
            }
        }
        .id("settings-alerts")
    }

    private var telegramSettings: some View {
        DisclosureCard(
            initiallyExpanded: telegramDisclosureDefaultExpanded,
            remembered: remembered("telegram"),
            accessibilityLabel: model.t("Telegram"),
            accessibilityValue: telegramSummaryText
        ) {
            deliverySummary(
                title: model.t("Telegram"),
                detail: telegramSummaryText,
                status: telegramEffectiveNotificationsEnabled ? model.t("Effective ON") : model.t("Effective OFF"),
                statusColor: telegramEffectiveNotificationsEnabled ? TokenPilotDesign.calm : TokenPilotDesign.textSecondary,
                systemImage: "paperplane"
            )
        } content: {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.section) {
                HStack(spacing: TokenPilotDesign.Spacing.md) {
                    Toggle(model.t("Enable Telegram Alerts"), isOn: $model.settings.telegram.isEnabled)
                    Spacer()
                    StatusBadge(
                        label: model.settings.telegram.isEnabled ? model.t("ON") : model.t("OFF"),
                        color: model.settings.telegram.isEnabled ? TokenPilotDesign.calm : TokenPilotDesign.textSecondary
                    )
                    StatusBadge(
                        label: model.hasSavedTelegramToken ? model.t("Token saved") : model.t("No token"),
                        color: model.hasSavedTelegramToken ? TokenPilotDesign.calm : TokenPilotDesign.warning
                    )
                    StatusBadge(
                        label: telegramEffectiveNotificationsEnabled ? model.t("Effective ON") : model.t("Effective OFF"),
                        color: telegramEffectiveNotificationsEnabled ? TokenPilotDesign.calm : TokenPilotDesign.textSecondary
                    )
                }

                SecureField(model.hasSavedTelegramToken ? model.t("Saved token hidden") : model.t("Bot Token"), text: $model.telegramTokenInput)
                    .textFieldStyle(.roundedBorder)
                TextField(model.t("Chat ID"), text: $model.settings.telegram.chatID)
                    .textFieldStyle(.roundedBorder)

                HStack(spacing: TokenPilotDesign.Spacing.md) {
                    Button(model.hasSavedTelegramToken ? model.t("Replace Token") : model.t("Save Token")) { model.saveTelegramToken() }
                    Button(model.t("Delete Token"), role: .destructive) { model.deleteTelegramToken() }
                        .disabled(!model.hasSavedTelegramToken)
                    Spacer()
                }
                HStack(spacing: TokenPilotDesign.Spacing.md) {
                    Button(model.t("Find Chat ID")) { Task { await model.findTelegramChatID() } }
                    Button(model.t("Send Test Message")) { Task { await model.sendTelegramTest() } }
                        .disabled(!telegramEffectiveNotificationsEnabled)
                    Spacer()
                    StatusBadge(
                        label: model.settings.telegram.chatID.isEmpty ? model.t("No chat ID") : model.t("Chat ID set"),
                        color: model.settings.telegram.chatID.isEmpty ? TokenPilotDesign.warning : TokenPilotDesign.calm
                    )
                }

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                    Text("\(model.t("Connection status")): \(model.localizedStatus(model.settings.telegram.connectionStatus))")
                    Text("\(model.t("Last test sent at")): \(TokenPilotFormatters.clock(model.settings.telegram.lastTestSentAt, language: model.settings.localization.language))")
                }
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                Text(model.t("Effective Telegram delivery requires Global notifications, Telegram notifications, Telegram alerts, a saved bot token, and a chat ID."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(model.t("Telegram OFF by default. Enable only after saving TokenPilot's own bot token."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                Text(model.t("Telegram alerts are optional. TokenPilot stores only its own bot token Keychain item and sends only alert messages when enabled."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
            }
        }
    }

    private var discordSettings: some View {
        DisclosureCard(
            initiallyExpanded: discordDisclosureDefaultExpanded,
            remembered: remembered("discord"),
            accessibilityLabel: model.t("Discord"),
            accessibilityValue: discordSummaryText
        ) {
            deliverySummary(
                title: model.t("Discord"),
                detail: discordSummaryText,
                status: discordEffectiveNotificationsEnabled ? model.t("Effective ON") : model.t("Effective OFF"),
                statusColor: discordEffectiveNotificationsEnabled ? TokenPilotDesign.calm : TokenPilotDesign.textSecondary,
                systemImage: "bubble.left.and.bubble.right"
            )
        } content: {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.section) {
                HStack(spacing: TokenPilotDesign.Spacing.md) {
                    Toggle(model.t("Enable Discord Alerts"), isOn: $model.settings.discord.isEnabled)
                    Spacer()
                    StatusBadge(
                        label: model.settings.discord.isEnabled ? model.t("ON") : model.t("OFF"),
                        color: model.settings.discord.isEnabled ? TokenPilotDesign.calm : TokenPilotDesign.textSecondary
                    )
                    StatusBadge(
                        label: model.hasSavedDiscordWebhook ? model.t("Webhook saved") : model.t("No webhook"),
                        color: model.hasSavedDiscordWebhook ? TokenPilotDesign.calm : TokenPilotDesign.warning
                    )
                    StatusBadge(
                        label: discordEffectiveNotificationsEnabled ? model.t("Effective ON") : model.t("Effective OFF"),
                        color: discordEffectiveNotificationsEnabled ? TokenPilotDesign.calm : TokenPilotDesign.textSecondary
                    )
                }

                SecureField(model.hasSavedDiscordWebhook ? model.t("Saved webhook hidden") : model.t("Discord Webhook URL"), text: $model.discordWebhookInput)
                    .textFieldStyle(.roundedBorder)

                HStack(spacing: TokenPilotDesign.Spacing.md) {
                    Button(model.hasSavedDiscordWebhook ? model.t("Replace Webhook") : model.t("Save Webhook")) { model.saveDiscordWebhook() }
                    Button(model.t("Delete Webhook"), role: .destructive) { model.deleteDiscordWebhook() }
                        .disabled(!model.hasSavedDiscordWebhook)
                    Button(model.t("Send Test Message")) { Task { await model.sendDiscordTest() } }
                        .disabled(!discordEffectiveNotificationsEnabled)
                    Spacer()
                }

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                    Text("\(model.t("Connection status")): \(model.localizedStatus(model.settings.discord.connectionStatus))")
                    Text("\(model.t("Last test sent at")): \(TokenPilotFormatters.clock(model.settings.discord.lastTestSentAt, language: model.settings.localization.language))")
                }
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                Text(model.t("Effective Discord delivery requires Global notifications, Discord notifications, Discord alerts, and a saved webhook."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(model.t("Discord OFF by default. Paste only a Discord channel webhook created for TokenPilot."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                Text(model.t("Webhook URL is stored in TokenPilot's own Keychain item and is never shown in plain text after saving."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
            }
        }
    }

    private var languageSettings: some View {
        DisclosureCard(
            remembered: remembered("language"),
            accessibilityLabel: model.t("Language"),
            accessibilityValue: model.settings.localization.language.displayName
        ) {
            DisclosureSummaryRow(
                title: model.t("Language"),
                subtitle: model.t("Language changes may require restarting TokenPilot."),
                status: model.settings.localization.language.displayName,
                statusColor: TokenPilotDesign.trust,
                systemImage: "globe"
            )
        } content: {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                Picker(model.t("Language"), selection: $model.settings.localization.language) {
                    ForEach(TokenPilotLanguage.allCases) { language in
                        // Display names intentionally NOT localized — each language
                        // shows in its own script (한국어, English, 简体中文, 日本語)
                        // which is the standard UX pattern for language selectors.
                        Text(language.displayName).tag(language)
                    }
                }
                .pickerStyle(.menu)
                Text(model.t("Language changes may require restarting TokenPilot."))
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
            }
        }
    }

    private var setupGuide: some View {
        DisclosureCard(
            remembered: remembered("guide"),
            accessibilityLabel: model.t("Setup Guide"),
            accessibilityValue: setupGuideSummaryText
        ) {
            DisclosureSummaryRow(
                title: model.t("Setup Guide"),
                subtitle: setupGuideSummaryText,
                status: model.t("Setup Guide"),
                statusColor: TokenPilotDesign.textSecondary,
                systemImage: "checkmark.seal"
            )
        } content: {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                GuideCard(
                    title: model.t("Connect Claude Code"),
                    status: model.sourceStatusText(.claude),
                    statusColor: model.sourceStatusColor(.claude),
                    detail: model.sourceDetailText(.claude),
                    explanation: model.t("Install the statusline bridge to read 5-hour and weekly limits. Your existing status line is preserved."),
                    primaryAction: model.t("Check Connection"),
                    copyText: model.isSandboxedRuntime ? model.claudeConnectCommand : claudeStatuslineSnippet,
                    onPrimary: { Task { await model.checkConnection(.claude) } },
                    onCopy: { model.copyClaudeSetup(script: claudeStatuslineSnippet) }
                )
                GuideCard(
                    title: model.t("Command Code"),
                    status: model.sourceStatusText(.commandcode),
                    statusColor: model.sourceStatusColor(.commandcode),
                    detail: model.sourceDetailText(.commandcode),
                    explanation: model.t("Reads local session transcripts only. Local spend is activity, not remaining quota."),
                    primaryAction: model.t("Check Connection"),
                    copyText: nil,
                    onPrimary: { Task { await model.checkConnection(.commandcode) } },
                    onCopy: nil
                )
                GuideCard(
                    title: model.t("Terminal status line"),
                    status: model.t("CLI"),
                    detail: "TokenPilot statusline",
                    explanation: model.t("Renders one TokenPilot line — model, remaining quota, today's tokens and cost — in a CLI status line. Copy the command, set it as your status line, then install the Claude bridge above so it keeps chaining to this line."),
                    primaryAction: model.t("Copy"),
                    copyText: nil,
                    onPrimary: { model.copyToClipboard(statuslineCommandSnippet) },
                    onCopy: nil
                )
                GuideCard(
                    title: model.t("Connect Antigravity CLI"),
                    status: model.sourceStatusText(.gemini),
                    statusColor: model.sourceStatusColor(.gemini),
                    detail: model.sourceDetailText(.gemini),
                    explanation: model.t("Install the local statusLine bridge, then run Check Connection."),
                    primaryAction: model.t("Check Connection"),
                    copyText: geminiSettingsSnippet,
                    onPrimary: { Task { await model.checkConnection(.gemini) } },
                    onCopy: { model.copyToClipboard(geminiSettingsSnippet) }
                )
                GuideCard(
                    title: model.t("DeepSeek"),
                    status: model.sourceStatusText(.deepseek),
                    statusColor: model.sourceStatusColor(.deepseek),
                    detail: model.sourceDetailText(.deepseek),
                    explanation: model.t("Save a DeepSeek API key to enable official balance checks."),
                    primaryAction: model.t("Check Connection"),
                    copyText: nil,
                    onPrimary: { Task { await model.checkConnection(.deepseek) } },
                    onCopy: nil
                )
                GuideCard(
                    title: model.t("Grok Build"),
                    status: model.sourceStatusText(.xai),
                    statusColor: model.sourceStatusColor(.xai),
                    detail: model.sourceDetailText(.xai),
                    explanation: model.t("Reads local context metadata only. This is not subscription quota."),
                    primaryAction: model.t("Check Connection"),
                    copyText: nil,
                    onPrimary: { Task { await model.checkConnection(.xai) } },
                    onCopy: nil
                )
                GuideCard(
                    title: model.t("Add Codex status"),
                    status: model.sourceStatusText(.codex),
                    statusColor: model.sourceStatusColor(.codex),
                    detail: model.sourceDetailText(.codex),
                    explanation: model.t("Run /status in Codex CLI and paste the result."),
                    primaryAction: model.t("Paste Status"),
                    copyText: nil,
                    onPrimary: { model.pasteCodexStatusFromClipboard() },
                    onCopy: nil
                )
                GuideCard(
                    title: model.t("opencode"),
                    status: model.sourceStatusText(.opencode),
                    statusColor: model.sourceStatusColor(.opencode),
                    detail: model.sourceDetailText(.opencode),
                    explanation: model.t("Detected automatically from the local session store. Nothing to configure."),
                    primaryAction: model.t("Check Connection"),
                    copyText: nil,
                    onPrimary: { Task { await model.checkConnection(.opencode) } },
                    onCopy: nil
                )
                GuideCard(
                    title: model.t("Kiro"),
                    status: model.sourceStatusText(.kiro),
                    statusColor: model.sourceStatusColor(.kiro),
                    detail: model.sourceDetailText(.kiro),
                    explanation: model.t("Detected automatically from local sessions. Usage is metered in credits, not tokens."),
                    primaryAction: model.t("Check Connection"),
                    copyText: nil,
                    onPrimary: { Task { await model.checkConnection(.kiro) } },
                    onCopy: nil
                )
                GuideCard(
                    title: model.t("JetBrains AI Assistant"),
                    status: model.sourceStatusText(.jetbrains),
                    statusColor: model.sourceStatusColor(.jetbrains),
                    detail: model.sourceDetailText(.jetbrains),
                    explanation: model.t("Reads the local JetBrains IDE quota cache. No account or API key is needed."),
                    primaryAction: model.t("Check Connection"),
                    copyText: nil,
                    onPrimary: { Task { await model.checkConnection(.jetbrains) } },
                    onCopy: nil
                )
                GuideCard(
                    title: model.t("MiniMax"),
                    status: model.sourceStatusText(.minimax),
                    statusColor: model.sourceStatusColor(.minimax),
                    detail: model.sourceDetailText(.minimax),
                    explanation: model.t("Save a MiniMax API key to read the official Token Plan usage."),
                    primaryAction: model.t("Check Connection"),
                    copyText: nil,
                    onPrimary: { Task { await model.checkConnection(.minimax) } },
                    onCopy: nil
                )
                GuideCard(
                    title: model.t("Z.ai"),
                    status: model.sourceStatusText(.zai),
                    statusColor: model.sourceStatusColor(.zai),
                    detail: model.sourceDetailText(.zai),
                    explanation: model.t("Save a Z.ai API key to read the official GLM plan usage."),
                    primaryAction: model.t("Check Connection"),
                    copyText: nil,
                    onPrimary: { Task { await model.checkConnection(.zai) } },
                    onCopy: nil
                )
                GuideCard(
                    title: model.t("OpenRouter"),
                    status: model.sourceStatusText(.openrouter),
                    statusColor: model.sourceStatusColor(.openrouter),
                    detail: model.sourceDetailText(.openrouter),
                    explanation: model.t("Save an OpenRouter API key to read the official credits API."),
                    primaryAction: model.t("Check Connection"),
                    copyText: nil,
                    onPrimary: { Task { await model.checkConnection(.openrouter) } },
                    onCopy: nil
                )
                GuideCard(
                    title: model.t("Enable Notifications"),
                    status: model.settings.notificationPermissionStatus.localizedLabel(language: model.settings.localization.language),
                    explanation: model.t("Request macOS permission, then send a test alert."),
                    primaryAction: model.t("Request Permission"),
                    copyText: nil,
                    onPrimary: { Task { await model.requestNotificationPermission() } },
                    onCopy: nil
                )
                GuideCard(
                    title: model.t("Optional Telegram Alerts"),
                    status: model.localizedStatus(model.settings.telegram.connectionStatus),
                    explanation: model.t("Create a bot with BotFather, send it a message, paste token and chat ID, then test."),
                    primaryAction: model.t("Send Test Message"),
                    copyText: nil,
                    onPrimary: { Task { await model.sendTelegramTest() } },
                    onCopy: nil
                )
                GuideCard(
                    title: model.t("Optional Discord Alerts"),
                    status: model.localizedStatus(model.settings.discord.connectionStatus),
                    explanation: model.t("Create a Discord channel webhook, paste it once, then send a test message."),
                    primaryAction: model.t("Send Test Message"),
                    copyText: nil,
                    onPrimary: { Task { await model.sendDiscordTest() } },
                    onCopy: nil
                )
            }
        }
    }

    private var privacySettings: some View {
        DisclosureCard(
            initiallyExpanded: privacyDetailsDefaultExpanded,
            remembered: remembered("privacy"),
            accessibilityLabel: model.t("Privacy"),
            accessibilityValue: privacySummaryText
        ) {
            DisclosureSummaryRow(
                title: model.t("Privacy"),
                status: model.settings.showMockDataWhenDisconnected ? model.t("Mock preview") : model.t("Live only"),
                statusColor: model.settings.showMockDataWhenDisconnected ? TokenPilotDesign.warning : TokenPilotDesign.trust,
                systemImage: "lock.shield"
            )
        } content: {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                Toggle(isOn: $model.settings.showMockDataWhenDisconnected) {
                    Text(model.t("Preview sample data when no source is connected"))
                        .fixedSize(horizontal: false, vertical: true)
                }
                privacyLine(model.t("Sample preview is optional and off by default so release builds never look connected before setup."))
                privacyLine(model.t("Reads local usage metadata and selected files only."))
                privacyLine(model.t("Does not read browser cookies or other Keychain items."))
                if model.isSandboxedRuntime {
                    privacyLine("\(model.providerDisplayName(.xai)): \(model.t("Reads only local context metadata from ~/.grok/sessions/**/signals.json. It never reads auth.json, OAuth tokens, prompts, or responses."))")
                } else {
                    privacyLine(model.t("Codex experimental connector is opt-in, local-only, and never reads, displays, stores, or exports Codex access tokens."))
                    privacyLine(model.t("Grok local context reads only signals.json metadata. The separate experimental OAuth weekly feature is default-off and reads the fixed auth descriptor only after explicit consent."))
                }
                privacyLine(model.t("Telegram and Discord send only alert messages when enabled."))
                TokenPilotSeparator()
                HStack(spacing: TokenPilotDesign.Spacing.lg) {
                    Link(model.t("Privacy Policy"), destination: URL(string: "https://github.com/eowlsdh/TokenPilot/blob/main/docs/PRIVACY.md")!)
                    Link(model.t("Terms of Use"), destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    Spacer(minLength: 0)
                }
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.status(.goal))
            }
        }
        .id("settings-privacy")
    }

    private var runtimeRecoveryBanner: some View {
        HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.md) {
            Image(systemName: "exclamationmark.arrow.triangle.2.circlepath")
                .foregroundStyle(TokenPilotDesign.warning)
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                Text(model.t("Capacity runtime recovery required"))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    .foregroundStyle(TokenPilotDesign.textPrimary)
                Text(model.t("Capacity alerts use safe defaults until local runtime state is readable again."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                CockpitActionButton(title: model.t("Refresh provider health"), isCompact: true) {
                    Task { await model.refresh() }
                }
            }
        }
        .padding(TokenPilotDesign.Spacing.md)
        .glassSurface(cornerRadius: TokenPilotDesign.Radius.card, surface: .cardMuted)
        .clipShape(RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.card, style: .continuous)
                .stroke(TokenPilotDesign.warning, lineWidth: 1)
        )
    }

    private var capacityRefreshNotes: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
            Text(model.t("Capacity refresh notes"))
                .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                .foregroundStyle(TokenPilotDesign.textSecondary)
            ForEach(Array(model.capacityRefreshErrors.prefix(3))) { error in
                Text("\(model.providerDisplayName(error.provider)): \(error.localizedMessage(model.settings.localization.language))")
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .lineLimit(2)
            }
        }
        .padding(TokenPilotDesign.Spacing.sm)
        .background(TokenPilotDesign.surface(.cardMuted))
        .clipShape(RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.card, style: .continuous))
    }

    private var notificationEffectiveSummary: some View {
        HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.md) {
            Image(systemName: hasEffectiveNotificationChannel ? "bell.badge" : "bell.slash")
                .foregroundStyle(hasEffectiveNotificationChannel ? TokenPilotDesign.calm : TokenPilotDesign.textSecondary)
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xxs) {
                Text(model.t("Effective notification delivery"))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    .foregroundStyle(TokenPilotDesign.textPrimary)
                Text(notificationEffectiveDetail)
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            StatusBadge(
                label: hasEffectiveNotificationChannel ? model.t("Effective ON") : model.t("Effective OFF"),
                color: hasEffectiveNotificationChannel ? TokenPilotDesign.calm : TokenPilotDesign.textSecondary
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(model.t("Effective notification delivery"))
        .accessibilityValue(notificationEffectiveDetail)
    }

    private var readyProviderCount: Int {
        model.providerDiagnostics.filter { diagnostic in
            diagnostic.status == .connected
        }.count
    }

    private var sourceHealthProviderCount: Int {
        model.providerDiagnostics.filter { diagnostic in
            diagnostic.status != .disabled
        }.count
    }

    /// Source health and Provider Diagnostics open by default only when something needs looking at.
    /// When every source is fine, the summary card above already says so, and opening both cards
    /// anyway made Settings the most expensive screen to switch to — measured 166 ms per switch with
    /// them open, ~100 ms closed. The user's own choice is remembered either way.
    private var healthNeedsAttention: Bool {
        attentionProviderCount > 0 || model.capacityRuntimeRecoveryRequired
    }

    private var attentionProviderCount: Int {
        model.providerDiagnostics.filter { diagnostic in
            diagnostic.status != .connected && diagnostic.status != .disabled
        }.count
    }

    private var macOSRouteAvailable: Bool {
        model.settings.macOSNotificationsEnabled && model.settings.notificationPermissionStatus == .granted
    }

    private var telegramRouteAvailable: Bool {
        model.settings.telegramNotificationsEnabled &&
        model.settings.telegram.isEnabled &&
        model.hasSavedTelegramToken &&
        !model.settings.telegram.chatID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var discordRouteAvailable: Bool {
        model.settings.discordNotificationsEnabled &&
        model.settings.discord.isEnabled &&
        model.hasSavedDiscordWebhook
    }

    private var telegramEffectiveNotificationsEnabled: Bool {
        model.settings.globalNotificationsEnabled && telegramRouteAvailable
    }

    private var discordEffectiveNotificationsEnabled: Bool {
        model.settings.globalNotificationsEnabled && discordRouteAvailable
    }

    private var hasEffectiveNotificationChannel: Bool {
        model.settings.globalNotificationsEnabled &&
        (macOSRouteAvailable || telegramRouteAvailable || discordRouteAvailable)
    }

    private var activeNotificationChannelCount: Int {
        guard model.settings.globalNotificationsEnabled else { return 0 }
        return [macOSRouteAvailable, telegramRouteAvailable, discordRouteAvailable].filter { $0 }.count
    }

    private var notificationEffectiveDetail: String {
        guard model.settings.globalNotificationsEnabled else {
            return model.t("Global notifications are off.")
        }
        let enabled = [
            macOSRouteAvailable ? "macOS" : nil,
            telegramRouteAvailable ? "Telegram" : nil,
            discordRouteAvailable ? "Discord" : nil
        ].compactMap { $0 }
        guard !enabled.isEmpty else {
            return model.t("No effective notification channels.")
        }
        return String(format: model.t("Effective channels: %@"), enabled.joined(separator: " · "))
    }
    private var sourceHealthSummaryText: String {
        "\(readyProviderCount)/\(sourceHealthProviderCount) \(model.t("sources ready")) · \(model.capacityRuntimeRecoveryRequired ? model.t("Recovery needed") : model.t("Runtime ready")) · \(attentionProviderCount) \(model.t("needs attention"))"
    }

    private var sourceHealthStatusLabel: String {
        if model.capacityRuntimeRecoveryRequired {
            return model.t("Recovery needed")
        }
        if attentionProviderCount > 0 {
            return "\(attentionProviderCount) \(model.t("needs attention"))"
        }
        return model.t("Runtime ready")
    }

    private var sourceHealthStatusColor: Color {
        if model.capacityRuntimeRecoveryRequired || attentionProviderCount > 0 || readyProviderCount == 0 {
            return TokenPilotDesign.warning
        }
        return TokenPilotDesign.calm
    }

    /// Counts, not the card's own title again ("Provider Diagnostics · 5 needs attention" sat under
    /// the heading "Provider Diagnostics").
    private var providerDiagnosticsSummaryText: String {
        let connected = model.providerDiagnostics.filter { $0.status == .connected }.count
        return "\(connected) \(model.t("Connected")) · \(attentionProviderCount) \(model.t("needs attention"))"
    }

    private var providerDiagnosticsStatusLabel: String {
        if !model.capacityRefreshErrors.isEmpty {
            return model.t("Capacity refresh notes")
        }
        if attentionProviderCount > 0 {
            return "\(attentionProviderCount) \(model.t("needs attention"))"
        }
        return model.t("Runtime ready")
    }

    private var providerDiagnosticsStatusColor: Color {
        model.capacityRefreshErrors.isEmpty && attentionProviderCount == 0 ? TokenPilotDesign.calm : TokenPilotDesign.warning
    }

    private var privacySummaryText: String {
        model.t("Reads local metadata and selected files only; secrets stay hidden; raw paths, prompts, and responses are excluded.")
    }

    private var privacyDetailsDefaultExpanded: Bool {
        !model.providerDiagnostics.contains { $0.status == .connected }
    }

    private var notificationSummaryText: String {
        "\(model.t("Permission")): \(model.settings.notificationPermissionStatus.localizedLabel(language: model.settings.localization.language)) · \(notificationEffectiveDetail)"
    }

    private var telegramSummaryText: String {
        let token = model.hasSavedTelegramToken ? model.t("Token saved") : model.t("No token")
        let chat = model.settings.telegram.chatID.isEmpty ? model.t("No chat ID") : model.t("Chat ID set")
        return "\(token) · \(chat) · \(model.t("Connection status")): \(model.localizedStatus(model.settings.telegram.connectionStatus)) · \(model.t("Next action")): \(telegramNextActionText)"
    }

    private var telegramDisclosureDefaultExpanded: Bool {
        model.settings.telegram.isEnabled || statusIndicatesError(model.settings.telegram.connectionStatus)
    }

    private var telegramNextActionText: String {
        if !model.settings.telegram.isEnabled {
            return model.t("Enable Telegram Alerts")
        }
        if !model.hasSavedTelegramToken {
            return model.t("Save Token")
        }
        if model.settings.telegram.chatID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return model.t("Find Chat ID")
        }
        if !model.settings.globalNotificationsEnabled {
            return model.t("Global notifications")
        }
        if !model.settings.telegramNotificationsEnabled {
            return model.t("Telegram notifications")
        }
        return model.t("Send Test Message")
    }

    private var discordSummaryText: String {
        let webhook = model.hasSavedDiscordWebhook ? model.t("Webhook saved") : model.t("No webhook")
        return "\(webhook) · \(model.t("Connection status")): \(model.localizedStatus(model.settings.discord.connectionStatus)) · \(model.t("Next action")): \(discordNextActionText)"
    }

    private var discordDisclosureDefaultExpanded: Bool {
        model.settings.discord.isEnabled || statusIndicatesError(model.settings.discord.connectionStatus)
    }

    private var discordNextActionText: String {
        if !model.settings.discord.isEnabled {
            return model.t("Enable Discord Alerts")
        }
        if !model.hasSavedDiscordWebhook {
            return model.t("Save Webhook")
        }
        if !model.settings.globalNotificationsEnabled {
            return model.t("Global notifications")
        }
        if !model.settings.discordNotificationsEnabled {
            return model.t("Discord notifications")
        }
        return model.t("Send Test Message")
    }

    private var setupGuideSummaryText: String {
        "\(model.t("Connect Claude Code")) · \(model.t("Connect Antigravity CLI")) · \(model.t("DeepSeek")) · \(model.t("Grok Build")) · \(model.t("Add Codex status"))"
    }

    private var privacyTruthChips: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                SemanticChip(label: model.t("Local metadata only"), systemImage: "externaldrive", role: .truth)
                SemanticChip(label: model.t("Secrets hidden"), systemImage: "key.slash", role: .truth)
                Spacer(minLength: 0)
            }
            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                SemanticChip(label: model.t("Manual/experimental labels shown"), systemImage: "tag", role: .truth)
                Spacer(minLength: 0)
            }
        }
    }

    private func deliverySummary(
        title: String,
        detail: String,
        status: String,
        statusColor: Color,
        systemImage: String
    ) -> some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
            DisclosureSummaryRow(
                title: title,
                status: status,
                statusColor: statusColor,
                systemImage: systemImage
            )
            Text(detail)
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
    private func consoleSummaryRow(
        systemImage: String,
        title: String,
        detail: String,
        status: String,
        statusColor: Color
    ) -> some View {
        HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.md) {
            Image(systemName: systemImage)
                .font(TokenPilotDesign.Typography.glyph)
                .foregroundStyle(statusColor)
                .frame(width: 24, height: 24)
                .background(TokenPilotDesign.surface(.cardMuted))
                .clipShape(RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xxs) {
                Text(title)
                    .font(TokenPilotDesign.Typography.cardTitle)
                    .foregroundStyle(TokenPilotDesign.textPrimary)
                Text(detail)
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: TokenPilotDesign.Spacing.sm)

            StatusBadge(label: status, color: statusColor)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(spokenSentences(detail, status))
    }

    /// Joins sentences for VoiceOver. Most parts already end in a full stop, and joining them with
    /// ". " read "켜세요.. 비밀값 필요 없음".
    private func spokenSentences(_ parts: String...) -> String {
        parts
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".。 ")) }
            .filter { !$0.isEmpty }
            .joined(separator: ". ")
    }

    private func remembered(_ card: String) -> Binding<Bool?> {
        Binding(
            get: { model.settingsCardExpansion[card] },
            set: { model.settingsCardExpansion[card] = $0 }
        )
    }

    private func providerSetupDisclosure<Content: View>(
        provider: Provider,
        title: String,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        let diagnostic = providerDiagnostic(for: provider)
        let status = model.sourceStatusText(provider)
        let detail = model.sourceDetailText(provider)

        return DisclosureCard(
            initiallyExpanded: providerDefaultExpanded(provider),
            remembered: remembered("provider.\(provider.rawValue)"),
            accessibilityLabel: "\(title), \(status)",
            accessibilityValue: spokenSentences(detail, "\(model.t("Next action")): \(model.diagnosticNextActionText(diagnostic))", providerSecretSummary(provider))
        ) {
            providerSetupSummary(provider: provider, title: title, diagnostic: diagnostic)
        } content: {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                content()
            }
        }
    }

    private func providerSetupSummary(
        provider: Provider,
        title: String,
        diagnostic: ProviderConnectionDiagnostic
    ) -> some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
            CompactProviderStatusRow(
                provider: provider,
                title: title,
                subtitle: model.sourceDetailText(provider),
                providerMarkSize: 30
            ) {
                StatusBadge(
                    label: model.sourceStatusText(provider),
                    color: model.sourceStatusColor(provider)
                )
            }

            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                SemanticChip(
                    label: "\(model.t("Confidence")): \(diagnostic.confidence.localizedLabel(language: model.settings.localization.language))",
                    systemImage: "checkmark.seal",
                    color: TokenPilotDesign.confidenceColor(diagnostic.confidence)
                )
                SemanticChip(
                    label: providerSecretSummary(provider),
                    systemImage: providerSecretSystemImage(provider),
                    color: providerSecretColor(provider)
                )
                Spacer(minLength: 0)
            }

            Text("\(model.t("Next action")): \(model.diagnosticNextActionText(diagnostic))")
                .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var providerSetupOrder: [Provider] {
        [.claude, .gemini, .deepseek, .xai, .codex, .opencode, .kiro, .commandcode, .jetbrains, .minimax, .zai, .openrouter]
    }

    private var firstAttentionProvider: Provider? {
        providerSetupOrder.first { providerNeedsAttention($0) }
    }

    private func providerDefaultExpanded(_ provider: Provider) -> Bool {
        firstAttentionProvider == provider
    }

    private func providerNeedsAttention(_ provider: Provider) -> Bool {
        let diagnostic = providerDiagnostic(for: provider)
        return diagnostic.status != .connected && diagnostic.status != .disabled
    }

    private func providerDiagnostic(for provider: Provider) -> ProviderConnectionDiagnostic {
        model.providerDiagnostic(for: provider)
    }

    private func providerSecretSummary(_ provider: Provider) -> String {
        switch provider {
        case .deepseek:
            return model.hasSavedDeepSeekAPIKey ? model.t("API key saved") : model.t("API key required")
        case .xai:
            return model.t("No secret required")
        case .codex:
            return model.t("No Codex token stored")
        case .minimax, .zai, .openrouter:
            return hasSavedAPIKey(provider) ? model.t("API key saved") : model.t("API key required")
        case .claude, .gemini, .opencode, .kiro, .jetbrains, .commandcode:
            return model.t("No secret required")
        }
    }

    /// Reads the presence the ViewModel already keeps, rather than querying the Keychain from
    /// inside a view body — this ran a synchronous `SecItemCopyMatching` on every render.
    private func hasSavedAPIKey(_ provider: Provider) -> Bool {
        switch provider {
        case .deepseek: return model.hasSavedDeepSeekAPIKey
        case .minimax: return model.hasSavedMinimaxAPIKey
        case .zai: return model.hasSavedZAIAPIKey
        case .openrouter: return model.hasSavedOpenRouterAPIKey
        default: return false
        }
    }

    /// The four providers that cannot report anything until a key is stored.
    ///
    /// Only DeepSeek used to be asked. The other three said "API key required" in the same trust
    /// colour and the same `key.slash` glyph as the providers that say "No secret required", so the
    /// one provider actually blocked looked exactly like the ones that were fine.
    private func providerNeedsAPIKey(_ provider: Provider) -> Bool {
        switch provider {
        case .deepseek, .minimax, .zai, .openrouter: return !hasSavedAPIKey(provider)
        default: return false
        }
    }

    private func providerSecretColor(_ provider: Provider) -> Color {
        providerNeedsAPIKey(provider) ? TokenPilotDesign.warning : TokenPilotDesign.trust
    }

    private func providerSecretSystemImage(_ provider: Provider) -> String {
        providerNeedsAPIKey(provider) ? "key" : "key.slash"
    }

    private func statusIndicatesError(_ status: String) -> Bool {
        let normalized = status.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return normalized.contains("failed") ||
            normalized.contains("denied") ||
            normalized.contains("invalid") ||
            normalized.contains("error")
    }

    private func sourceSelectionBadge(isSelected: Bool) -> some View {
        StatusBadge(
            label: isSelected ? model.t("Source selected") : model.t("Auto-detect only"),
            color: isSelected ? TokenPilotDesign.calm : TokenPilotDesign.textSecondary
        )
    }
    private var hasAvailableSecondaryProvider: Bool {
        Provider.allCases.contains {
            model.isProviderEnabled($0) && $0 != model.settings.menuBarDisplayTarget
        }
    }

    private var menuBarStyleBinding: Binding<MenuBarDisplayStyle> {
        Binding(
            get: { model.settings.menuBarDisplayStyle },
            set: { model.setMenuBarDisplayStyle($0) }
        )
    }
    private var menuBarPrimaryMetricBinding: Binding<MenuBarPrimaryMetric> {
        Binding(
            get: { model.settings.menuBarPrimaryMetric },
            set: { model.setMenuBarPrimaryMetric($0) }
        )
    }
    private var menuBarWidthLimitBinding: Binding<MenuBarWidthLimit> {
        Binding(
            get: { model.settings.menuBarWidthLimit },
            set: { model.setMenuBarWidthLimit($0) }
        )
    }
    private var menuBarTrendStyleBinding: Binding<MenuBarTrendStyle> {
        Binding(
            get: { model.settings.menuBarTrendStyle },
            set: { model.setMenuBarTrendStyle($0) }
        )
    }
    private var menuBarProviderGroupingBinding: Binding<MenuBarProviderGrouping> {
        Binding(
            get: { model.settings.menuBarProviderGrouping },
            set: { model.setMenuBarProviderGrouping($0) }
        )
    }

    private func menuBarMetricProviderBinding(for provider: Provider) -> Binding<Bool> {
        Binding(
            get: { model.settings.menuBarMetricProviders.contains(provider) },
            set: { model.setMenuBarMetricProvider(provider, isVisible: $0) }
        )
    }

    private var menuBarTargetBinding: Binding<Provider?> {
        Binding(
            get: { model.settings.menuBarDisplayTarget },
            set: { model.setMenuBarDisplayTarget($0) }
        )
    }

    private var menuBarShowsSecondaryBinding: Binding<Bool> {
        Binding(
            get: { model.settings.menuBarShowsSecondaryProvider },
            set: { model.setMenuBarShowsSecondaryProvider($0) }
        )
    }

    /// Consent is stored as a version integer so a future contract change cannot inherit it.
    private var kiroUsageLimitsBinding: Binding<Bool> {
        Binding(
            get: { model.settings.kiro.usageLimitsEnabled },
            set: { enabled in
                model.settings.kiro = KiroSettings(
                    usageLimitsConsentVersion: enabled ? KiroSettings.usageLimitsConsentVersionCurrent : nil
                )
            }
        )
    }

    private var openCodeRateLimitBinding: Binding<Bool> {
        Binding(
            get: { model.settings.openCode.rateLimitProbeEnabled },
            set: { enabled in
                model.settings.openCode = OpenCodeSettings(
                    rateLimitConsentVersion: enabled ? OpenCodeSettings.rateLimitConsentVersionCurrent : nil
                )
            }
        )
    }

    private var claudeUsageProbeBinding: Binding<Bool> {
        Binding(
            get: { model.settings.experimentalUsage.claudeProbeEnabled },
            set: { enabled in
                model.settings.experimentalUsage = ExperimentalUsageSettings(
                    claudeConsentVersion: enabled ? ExperimentalUsageSettings.claudeConsentVersionCurrent : nil,
                    codexConsentVersion: model.settings.experimentalUsage.codexConsentVersion,
                    grokTierConsentVersion: model.settings.experimentalUsage.grokTierConsentVersion
                )
            }
        )
    }

    private var codexUsageProbeBinding: Binding<Bool> {
        Binding(
            get: { model.settings.experimentalUsage.codexProbeEnabled },
            set: { enabled in
                model.settings.experimentalUsage = ExperimentalUsageSettings(
                    claudeConsentVersion: model.settings.experimentalUsage.claudeConsentVersion,
                    codexConsentVersion: enabled ? ExperimentalUsageSettings.codexConsentVersionCurrent : nil,
                    grokTierConsentVersion: model.settings.experimentalUsage.grokTierConsentVersion
                )
            }
        )
    }

    private var grokTierProbeBinding: Binding<Bool> {
        Binding(
            get: { model.settings.experimentalUsage.grokTierProbeEnabled },
            set: { enabled in
                model.settings.experimentalUsage = ExperimentalUsageSettings(
                    claudeConsentVersion: model.settings.experimentalUsage.claudeConsentVersion,
                    codexConsentVersion: model.settings.experimentalUsage.codexConsentVersion,
                    grokTierConsentVersion: enabled ? ExperimentalUsageSettings.grokTierConsentVersionCurrent : nil
                )
            }
        )
    }

    private var menuBarSecondaryTargetBinding: Binding<Provider?> {
        Binding(
            get: { model.settings.menuBarSecondaryDisplayTarget },
            set: { model.setMenuBarSecondaryDisplayTarget($0) }
        )
    }


    private func providerDiagnosticRow(_ diagnostic: ProviderConnectionDiagnostic) -> some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
            HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.md) {
                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xxs) {
                    Text(model.providerDisplayName(diagnostic.provider))
                        .font(TokenPilotDesign.Typography.caption.weight(.bold))
                    Text("\(model.t("Last checked")): \(model.diagnosticLastCheckedText(diagnostic))")
                        .font(TokenPilotDesign.Typography.explanation)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: TokenPilotDesign.Spacing.xxs) {
                    Text(model.diagnosticStatusText(diagnostic))
                        .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                        .foregroundStyle(model.diagnosticStatusColor(diagnostic))
                    Text("\(model.t("Confidence")): \(diagnostic.confidence.localizedLabel(language: model.settings.localization.language))")
                        .font(TokenPilotDesign.Typography.explanation)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                }
            }

            let nextAction = model.diagnosticNextActionText(diagnostic)
            let detail = model.diagnosticDetailText(diagnostic)
            // Emphasised only when there is something to do; a connected provider's "refresh if it
            // looks stale" read as the loudest line on the card.
            let needsAction = diagnostic.status != .connected
            Text(nextAction)
                .font(TokenPilotDesign.Typography.caption.weight(needsAction ? .semibold : .regular))
                .foregroundStyle(needsAction ? TokenPilotDesign.textPrimary : TokenPilotDesign.textSecondary)
            if detail != nextAction {
                Text(detail)
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
            }
        }
        .padding(TokenPilotDesign.Spacing.md)
        .glassSurface(cornerRadius: TokenPilotDesign.Radius.card, surface: .cardMuted)
        .clipShape(RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.card, style: .continuous))
    }
    private func providerStatusRow(_ provider: Provider) -> some View {
        HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.md) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xxs) {
                Text(model.providerDisplayName(provider))
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                Text(model.providerStatusDetailText(provider))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
            }
            Spacer(minLength: 0)
            Text(model.providerStatusText(provider))
                .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                .foregroundStyle(providerStatusColor(provider))
        }
        .padding(TokenPilotDesign.Spacing.md)
        .glassSurface(cornerRadius: TokenPilotDesign.Radius.card, surface: .cardMuted)
        .clipShape(RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.card, style: .continuous))
    }

    private func providerStatusColor(_ provider: Provider) -> Color {
        guard let report = model.providerStatusReports[provider] else {
            return TokenPilotDesign.textSecondary
        }
        switch report.health {
        case .operational: return TokenPilotDesign.calm
        case .degraded: return TokenPilotDesign.status(.warning)
        case .outage: return TokenPilotDesign.status(.danger)
        case .unknown: return TokenPilotDesign.textTertiary
        }
    }

    private var statusPageProviders: [Provider] {
        Array(ProviderStatusService.statuspageEndpoints.keys)
            .sorted { $0.rawValue < $1.rawValue }
    }

    /// The provider's official mark beside its name; a turned-off provider's mark is greyed out, so
    /// on and off differ in more than the text colour.
    private func providerToggle(_ provider: Provider) -> some View {
        let isOn = model.isProviderEnabled(provider)
        return SettingsProviderToggleTile(
            provider: provider,
            title: model.providerDisplayName(provider),
            isOn: isOn,
            action: { model.setProvider(provider, isEnabled: !isOn) }
        )
    }


    private func privacyLine(_ text: String) -> some View {
        HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.md) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(TokenPilotDesign.calm)
            Text(text)
                .font(TokenPilotDesign.Typography.caption)
                .foregroundStyle(TokenPilotDesign.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }


    /// The status line command, quoted for a shell and pointing at this build's own executable.
    ///
    /// Copied on demand rather than rendered into the card: the setup guide shows
    /// the command by name and keeps the resolved local path out of the UI.
    private var statuslineCommandSnippet: String {
        "\"\(statuslineExecutablePath)\" statusline"
    }

    private var statuslineExecutablePath: String {
        Bundle.main.executableURL?.path ?? "/Applications/TokenPilot.app/Contents/MacOS/TokenMonitor"
    }

    private var claudeStatuslineSnippet: String {
        """
        #!/usr/bin/env bash
        set -euo pipefail

        TOKENPILOT_DIR="$HOME/Library/Application Support/TokenPilot"
        CLAUDE_DIR="$HOME/.claude"
        WRITER="$TOKENPILOT_DIR/claude-statusline-writer.py"
        COMMAND="$TOKENPILOT_DIR/claude-statusline.sh"
        SETTINGS="$CLAUDE_DIR/settings.json"

        mkdir -p "$TOKENPILOT_DIR" "$CLAUDE_DIR"

        cat > "$WRITER" <<'PY'
        #!/usr/bin/env python3
        import json
        import os
        import subprocess
        import sys
        import tempfile

        def safe_int(value):
            if isinstance(value, bool):
                return 0
            try:
                return max(int(value), 0)
            except (TypeError, ValueError):
                return 0

        def safe_float(value):
            if isinstance(value, bool):
                return None
            try:
                return float(value)
            except (TypeError, ValueError):
                return None

        def safe_text(value, limit=120):
            if isinstance(value, str):
                text = value
            elif isinstance(value, (int, float)) and not isinstance(value, bool):
                text = str(value)
            else:
                return None
            text = " ".join(text.split())
            return text[:limit] if text else None

        def window(source):
            if not isinstance(source, dict):
                return None
            used = safe_float(source.get("used_percentage"))
            if used is None:
                remaining = safe_float(source.get("remaining_percentage"))
                if remaining is not None:
                    used = max(0.0, min(100.0, 100.0 - remaining))
            if used is None:
                return None
            out = {"used_percentage": max(0.0, min(100.0, used))}
            resets = safe_text(source.get("resets_at") or source.get("reset_at"), 64)
            if resets:
                out["resets_at"] = resets
            return out

        raw = sys.stdin.read()
        try:
            data = json.loads(raw) if raw.strip() else {}
        except Exception:
            data = {}
        if not isinstance(data, dict):
            data = {}

        context = data.get("context_window") if isinstance(data.get("context_window"), dict) else {}
        usage = context.get("current_usage") if isinstance(context.get("current_usage"), dict) else {}
        model = data.get("model") if isinstance(data.get("model"), dict) else {}
        limits = data.get("rate_limits") if isinstance(data.get("rate_limits"), dict) else {}
        cost = data.get("cost") if isinstance(data.get("cost"), dict) else {}

        safe = {
            "model": {
                "id": safe_text(model.get("id")),
                "display_name": safe_text(model.get("display_name"))
            },
            "context_window": {
                "used_percentage": safe_float(context.get("used_percentage")),
                "current_usage": {
                    "input_tokens": safe_int(usage.get("input_tokens")),
                    "output_tokens": safe_int(usage.get("output_tokens")),
                    "cache_creation_input_tokens": safe_int(usage.get("cache_creation_input_tokens")),
                    "cache_read_input_tokens": safe_int(usage.get("cache_read_input_tokens"))
                }
            }
        }

        rate_limits = {}
        for key in ("five_hour", "seven_day"):
            parsed = window(limits.get(key))
            if parsed:
                rate_limits[key] = parsed
        if rate_limits:
            safe["rate_limits"] = rate_limits

        total_cost = safe_float(cost.get("total_cost_usd"))
        if total_cost is not None and total_cost >= 0:
            safe["cost"] = {"total_cost_usd": total_cost}

        target = os.path.join(
            os.path.expanduser("~/Library/Application Support/TokenPilot"),
            "claude-statusline.json"
        )
        os.makedirs(os.path.dirname(target), exist_ok=True)
        fd, tmp = tempfile.mkstemp(prefix=".claude-statusline-", suffix=".json", dir=os.path.dirname(target))
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump(safe, handle, ensure_ascii=False, separators=(",", ":"))
            handle.write(chr(10))
        os.replace(tmp, target)

        # Chain to the previous statusLine so an existing prompt keeps rendering. TokenPilot only
        # observes the payload; it must not take over the user's status line output.
        previous = os.environ.get("TOKENPILOT_CLAUDE_PREVIOUS_STATUSLINE", "").strip()
        if previous:
            try:
                result = subprocess.run(
                    ["/bin/sh", "-c", previous],
                    input=raw,
                    capture_output=True,
                    text=True,
                    timeout=5
                )
                sys.stdout.write(result.stdout)
                sys.exit(0)
            except Exception:
                pass

        current = safe["context_window"]["current_usage"]
        tokens = sum(safe_int(current[key]) for key in current)
        label = safe["model"]["display_name"] or safe["model"]["id"] or "Claude"
        used = safe.get("rate_limits", {}).get("five_hour", {}).get("used_percentage")
        suffix = f" · 5h {used:.0f}%" if isinstance(used, float) else ""
        print(f"{label} · {tokens} tok{suffix}")
        PY

        chmod 700 "$WRITER"

        python3 - "$SETTINGS" "$COMMAND" "$WRITER" <<'PY'
        import json
        import os
        import shlex
        import shutil
        import sys
        import tempfile

        settings_path, command_path, writer_path = sys.argv[1], sys.argv[2], sys.argv[3]
        try:
            with open(settings_path, "r", encoding="utf-8") as handle:
                settings = json.load(handle)
        except FileNotFoundError:
            settings = {}
        except Exception as error:
            raise SystemExit(f"TokenPilot could not parse {settings_path}. Fix or back it up before installing: {error}")
        if not isinstance(settings, dict):
            raise SystemExit(f"TokenPilot expected {settings_path} to contain a JSON object.")

        existing = settings.get("statusLine")
        previous_command = ""
        if isinstance(existing, dict) and existing.get("type") == "command":
            candidate = existing.get("command")
            if isinstance(candidate, str) and candidate.strip() and command_path not in candidate:
                previous_command = candidate.strip()

        # Settings that already hold this bridge are not the ones to go back to.
        bridged = isinstance(existing, dict) and str(existing.get("command")).strip() == command_path
        backup_path = settings_path + ".tokenpilot-backup"
        if os.path.exists(settings_path) and not bridged and not os.path.exists(backup_path):
            shutil.copy2(settings_path, backup_path)
            print(f"Your settings from before TokenPilot: {backup_path}")

        # The wrapper records the payload for TokenPilot and then replays the user's original command,
        # so installing this bridge never removes an existing status line.
        with open(command_path, "w", encoding="utf-8") as handle:
            handle.write("#!/usr/bin/env bash\\n")
            handle.write("export TOKENPILOT_CLAUDE_PREVIOUS_STATUSLINE=%s\\n" % shlex.quote(previous_command))
            handle.write("exec python3 %s\\n" % shlex.quote(writer_path))
        os.chmod(command_path, 0o700)

        settings["statusLine"] = {"type": "command", "command": command_path}

        os.makedirs(os.path.dirname(settings_path), exist_ok=True)
        fd, tmp = tempfile.mkstemp(prefix=".settings-", suffix=".json", dir=os.path.dirname(settings_path))
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump(settings, handle, ensure_ascii=False, indent=2)
            handle.write(chr(10))
        os.replace(tmp, settings_path)

        if previous_command:
            print("TokenPilot chained the existing Claude status line: %s" % previous_command)
        else:
            print("TokenPilot installed the Claude status line bridge.")
        PY

        echo "Restart Claude Code, then press Check Connection in TokenPilot."
        """
    }

    private var geminiSettingsSnippet: String {
        """
        #!/usr/bin/env bash
        set -euo pipefail

        TOKENPILOT_DIR="$HOME/Library/Application Support/TokenPilot"
        ANTIGRAVITY_DIR="$HOME/.gemini/antigravity-cli"
        WRITER="$TOKENPILOT_DIR/antigravity-statusline-writer.py"
        COMMAND="$TOKENPILOT_DIR/antigravity-statusline.sh"
        SETTINGS="$ANTIGRAVITY_DIR/settings.json"

        mkdir -p "$TOKENPILOT_DIR" "$ANTIGRAVITY_DIR"

        cat > "$WRITER" <<'PY'
        #!/usr/bin/env python3
        import json
        import os
        import sys
        import tempfile

        def safe_int(value):
            if isinstance(value, bool):
                return 0
            try:
                return max(int(value), 0)
            except (TypeError, ValueError):
                return 0

        def safe_float(value):
            if isinstance(value, bool):
                return None
            try:
                return float(value)
            except (TypeError, ValueError):
                return None

        def safe_text(value, limit=120):
            if isinstance(value, str):
                text = value
            elif isinstance(value, (int, float, bool)):
                text = str(value)
            else:
                return None
            text = " ".join(text.split())
            if not text:
                return None
            return text[:limit]

        raw = sys.stdin.read()
        try:
            data = json.loads(raw) if raw.strip() else {}
        except Exception:
            data = {}

        context = data.get("context_window") if isinstance(data.get("context_window"), dict) else {}
        usage = context.get("current_usage") if isinstance(context.get("current_usage"), dict) else {}
        model = data.get("model") if isinstance(data.get("model"), dict) else {}
        safe = {
            "product": safe_text(data.get("product"), 64),
            "model": {
                "id": safe_text(model.get("id"), 120),
                "display_name": safe_text(model.get("display_name"), 120)
            },
            "context_window": {
                "total_input_tokens": safe_int(context.get("total_input_tokens")),
                "total_output_tokens": safe_int(context.get("total_output_tokens")),
                "context_window_size": safe_int(context.get("context_window_size")),
                "used_percentage": safe_float(context.get("used_percentage")),
                "remaining_percentage": safe_float(context.get("remaining_percentage")),
                "current_usage": {
                    "input_tokens": safe_int(usage.get("input_tokens")),
                    "output_tokens": safe_int(usage.get("output_tokens")),
                    "cache_creation_input_tokens": safe_int(usage.get("cache_creation_input_tokens")),
                    "cache_read_input_tokens": safe_int(usage.get("cache_read_input_tokens"))
                }
            }
        }

        target = os.path.expanduser("~/Library/Application Support/TokenPilot/antigravity-statusline.json")
        os.makedirs(os.path.dirname(target), exist_ok=True)
        fd, tmp = tempfile.mkstemp(prefix=".antigravity-statusline-", suffix=".json", dir=os.path.dirname(target))
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump(safe, handle, ensure_ascii=False, separators=(",", ":"))
            handle.write(chr(10))
        os.replace(tmp, target)

        current = safe["context_window"]["current_usage"]
        tokens = sum(safe_int(current.get(key)) for key in current)
        label = safe["model"]["display_name"] or safe["model"]["id"] or "Antigravity CLI"
        print(f"{label} · {tokens} tok")
        PY

        cat > "$COMMAND" <<'SH'
        #!/usr/bin/env bash
        python3 "$HOME/Library/Application Support/TokenPilot/antigravity-statusline-writer.py"
        SH
        chmod 700 "$WRITER" "$COMMAND"

        python3 - "$SETTINGS" "$COMMAND" <<'PY'
        import json
        import os
        import shutil
        import sys
        import tempfile

        settings_path, command_path = sys.argv[1], sys.argv[2]
        try:
            with open(settings_path, "r", encoding="utf-8") as handle:
                settings = json.load(handle)
        except FileNotFoundError:
            settings = {}
        except Exception as error:
            raise SystemExit(f"TokenPilot could not parse {settings_path}. Fix or back it up before installing: {error}")
        if not isinstance(settings, dict):
            raise SystemExit(f"TokenPilot expected {settings_path} to contain a JSON object.")

        # Settings that already hold this bridge are not the ones to go back to.
        existing = settings.get("statusLine")
        bridged = isinstance(existing, dict) and str(existing.get("command")).strip() == command_path
        backup_path = settings_path + ".tokenpilot-backup"
        if os.path.exists(settings_path) and not bridged and not os.path.exists(backup_path):
            shutil.copy2(settings_path, backup_path)
            print(f"Your settings from before TokenPilot: {backup_path}")

        settings["statusLine"] = {
            "type": "command",
            "command": command_path
        }

        os.makedirs(os.path.dirname(settings_path), exist_ok=True)
        fd, tmp = tempfile.mkstemp(prefix=".settings-", suffix=".json", dir=os.path.dirname(settings_path))
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump(settings, handle, ensure_ascii=False, indent=2)
            handle.write(chr(10))
        os.replace(tmp, settings_path)
        PY

        echo "TokenPilot Antigravity statusLine bridge installed."
        """
    }
}

struct CapacityAlertRuleRow: View {
    let row: CapacityAlertVisibilityRow
    @ObservedObject var model: TokenPilotViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
            HStack(alignment: .top, spacing: TokenPilotDesign.Spacing.md) {
                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xxs) {
                    Text(model.capacityAlertRowTitle(row))
                        .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                        .foregroundStyle(TokenPilotDesign.textPrimary)
                    Text(model.capacityAlertRowSubtitle(row))
                        .font(TokenPilotDesign.Typography.explanation)
                        .foregroundStyle(TokenPilotDesign.textSecondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                StatusBadge(
                    label: model.capacityAlertRowStatusText(row),
                    color: model.capacityAlertRowStatusColor(row)
                )
            }

            if !row.channels.isEmpty {
                HStack(spacing: TokenPilotDesign.Spacing.xs) {
                    ForEach(row.channels) { channel in
                        CapacityAlertInfoPill(
                            label: model.capacityAlertChannelPillText(channel),
                            color: model.capacityAlertChannelPillColor(channel),
                            isMuted: !channel.routed
                        )
                    }
                    Spacer(minLength: 0)
                }
            }

            if row.conditionKind == .percentThresholds, !row.readOnly {
                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                    Text(model.t("Alert at"))
                        .font(TokenPilotDesign.Typography.explanation)
                        .foregroundStyle(TokenPilotDesign.text(.secondary))
                    // Seven chips do not fit one 420pt row; the adaptive grid is the wrapping
                    // idiom this codebase already uses for chip rows.
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 54), spacing: TokenPilotDesign.Spacing.xs)],
                        alignment: .leading,
                        spacing: TokenPilotDesign.Spacing.xs
                    ) {
                        CapacityAlertThresholdChip(
                            label: model.t("Reset"),
                            isOn: row.percentThresholds.contains(where: \.isReset),
                            accessibilityLabel: "\(model.capacityAlertRowTitle(row)), \(model.t("Reset"))"
                        ) {
                            await model.toggleCapacityAlertReset(row: row)
                        }
                        ForEach(model.alertThresholdChoices(for: row), id: \.self) { percent in
                            CapacityAlertThresholdChip(
                                label: "\(percent)%",
                                isOn: row.percentThresholds.contains { $0.percent == percent },
                                accessibilityLabel: "\(model.capacityAlertRowTitle(row)), \(percent)%"
                            ) {
                                await model.toggleCapacityAlertThreshold(row: row, percent: percent)
                            }
                        }
                    }
                }
            }

            let detail = model.capacityAlertRowDetail(row)
            if !detail.isEmpty {
                Text(detail)
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, TokenPilotDesign.Spacing.md)
        .padding(.vertical, TokenPilotDesign.Spacing.sm)
        .glassSurface(cornerRadius: TokenPilotDesign.Radius.card, surface: .cardMuted)
        .clipShape(RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.card, style: .continuous))
    }
}

/// A threshold the user can switch on or off.
///
/// The model accepts any percentage from 1 to 100, but a 420pt popover is no place for numeric
/// entry per rule; these cover what the benchmarked trackers default to, and any value already
/// stored appears alongside them so editing one threshold never silently drops another.
struct CapacityAlertThresholdChip: View {
    let label: String
    let isOn: Bool
    let accessibilityLabel: String
    let action: () async -> Void

    @Environment(\.tokenPilotLanguage) private var language

    var body: some View {
        Button {
            Task { await action() }
        } label: {
            // A checkmark as well as the tint, so on and off differ in shape, not colour alone; the
            // 24 pt frame gives the ~21 pt capsule a usable hit area without making it look bigger.
            HStack(spacing: 3) {
                if isOn {
                    Image(systemName: "checkmark")
                        .font(.system(size: 8, weight: .heavy))
                }
                Text(label)
            }
                .font(TokenPilotDesign.Typography.badge)
                .padding(.horizontal, TokenPilotDesign.Spacing.sm)
                .padding(.vertical, TokenPilotDesign.Spacing.xs)
                .background(isOn ? TokenPilotDesign.trust.opacity(0.16) : TokenPilotDesign.surface(.badge))
                .overlay(
                    Capsule().stroke(isOn ? TokenPilotDesign.trust.opacity(0.35) : TokenPilotDesign.border, lineWidth: 1)
                )
                .foregroundStyle(isOn ? TokenPilotDesign.trust : TokenPilotDesign.text(.secondary))
                .clipShape(Capsule())
                .frame(minHeight: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        // The state is the only thing separating an armed threshold from a disarmed one for a
        // non-sighted user — the visual difference is colour and border. It was spoken in English
        // inside an otherwise Korean card.
        .accessibilityValue(Text(localized(isOn ? "ON" : "OFF", language: language)))
        .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
    }
}

struct CapacityAlertInfoPill: View {
    let label: String
    let color: Color
    var isMuted = false

    var body: some View {
        Text(label)
            .font(TokenPilotDesign.Typography.micro.weight(.bold))
            .padding(.horizontal, TokenPilotDesign.Spacing.sm)
            .padding(.vertical, TokenPilotDesign.Spacing.xs)
            .background(isMuted ? TokenPilotDesign.surface(.badge) : color.opacity(0.16))
            .overlay(
                Capsule().stroke(isMuted ? TokenPilotDesign.border : color.opacity(0.22), lineWidth: 1)
            )
            .foregroundStyle(isMuted ? TokenPilotDesign.text(.tertiary) : color)
            .clipShape(Capsule())
    }
}

struct GuideCard: View {
    @Environment(\.tokenPilotLanguage) private var language
    let title: String
    let status: String
    var statusColor: Color = TokenPilotDesign.textSecondary
    var detail: String? = nil
    let explanation: String
    let primaryAction: String
    let copyText: String?
    let onPrimary: () -> Void
    let onCopy: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
            HStack {
                Text(title)
                    .font(TokenPilotDesign.Typography.caption.weight(.bold))
                Spacer()
                Text(status)
                    .font(TokenPilotDesign.Typography.caption.weight(.semibold))
                    .foregroundStyle(statusColor)
            }
            Text(explanation)
                .font(TokenPilotDesign.Typography.explanation)
                .foregroundStyle(TokenPilotDesign.textSecondary)
            if let detail, !detail.isEmpty {
                Text(detail)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(TokenPilotDesign.textSecondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
            }
            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                CockpitActionButton(
                    title: primaryAction,
                    action: onPrimary
                )
                .accessibilityLabel("\(title), \(primaryAction)")
                if copyText != nil, let onCopy {
                    CockpitActionButton(
                        title: localized("Copy", language: language),
                        systemImage: "doc.on.doc",
                        action: onCopy
                    )
                }
                Spacer()
            }
        }
        .padding(TokenPilotDesign.Spacing.md)
        .glassSurface(cornerRadius: TokenPilotDesign.Radius.lg, surface: .cardMuted)
        .clipShape(RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.lg, style: .continuous))
    }
}

private struct SettingsProviderToggleTile: View {
    let provider: Provider
    let title: String
    let isOn: Bool
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        let accent = palette.accent(for: provider)
        Button(action: action) {
            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                ProviderSignatureMark(provider: provider, size: 16)
                    .saturation(isOn ? 1 : 0)
                    .opacity(isOn ? 1 : 0.45)

                Text(title)
                    .font(TokenPilotDesign.Typography.label.weight(isOn ? .semibold : .medium))
                    .foregroundStyle(isOn ? palette.text(.primary) : palette.text(.secondary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 0)

                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(TokenPilotDesign.Typography.caption)
                    .foregroundStyle(isOn ? accent : palette.text(.tertiary))
            }
            .padding(.horizontal, TokenPilotDesign.Spacing.md)
            .padding(.vertical, 8)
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
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? [.isSelected] : [])
    }
}
