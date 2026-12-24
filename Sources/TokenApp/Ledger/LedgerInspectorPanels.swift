import SwiftUI
import AppKit
import TokenCore

// MARK: - Providers

struct LedgerProvidersPage: View {
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.ledgerScheme) private var scheme

    private var language: TokenPilotLanguage { model.settings.localization.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            LedgerPageHeader(
                title: LedgerL10n.text("tab.providers", language),
                subtitle: LedgerL10n.text("providers.hint", language)
            )
            VStack(alignment: .leading, spacing: 10) {
                table(Provider.allCases.filter { model.isProviderEnabled($0) }, title: LedgerL10n.text("providers.enabled", language))
                LedgerButton(title: LedgerL10n.text("providers.checkAll", language)) {
                    Task { await model.checkAllConnections() }
                }
            }
            table(Provider.allCases.filter { !model.isProviderEnabled($0) }, title: LedgerL10n.text("providers.disabled", language))
        }
    }

    @ViewBuilder
    private func table(_ providers: [Provider], title: String) -> some View {
        if !providers.isEmpty {
            LedgerFormSection(title: title) {
                VStack(spacing: 0) {
                    ForEach(providers) { provider in
                        LedgerProviderSetupRow(model: model, provider: provider)
                        LedgerDivider().padding(.leading, provider == providers.last ? 0 : LedgerProviderSetupRow.textInset)
                    }
                }
                .padding(.top, -8)
            }
        }
    }
}

private struct LedgerProviderSetupRow: View {
    static let textInset: CGFloat = 32

    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.ledgerScheme) private var scheme
    let provider: Provider

    private var language: TokenPilotLanguage { model.settings.localization.language }
    private var enabled: Bool { model.isProviderEnabled(provider) }
    private var needsKey: Bool {
        [.deepseek, .minimax, .zai, .openrouter].contains(provider)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 0) {
                LedgerMark(provider: provider, size: 20)
                    .frame(width: Self.textInset, alignment: .leading)
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.providerDisplayName(provider))
                        .font(LedgerType.label(13, .medium))
                        .foregroundStyle(LedgerPalette.text(scheme))
                    if enabled {
                        Text(model.sourceStatusText(provider))
                            .font(LedgerType.label(11, .regular))
                            .foregroundStyle(LedgerPalette.textMuted(scheme))
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 12)
                HStack(spacing: 14) {
                    if enabled {
                        if !needsKey { folder }
                        LedgerTextLink(title: LedgerL10n.text("providers.check", language)) {
                            Task { await model.checkConnection(provider) }
                        }
                    }
                    LedgerSwitch(label: model.providerDisplayName(provider), isOn: enabled) { newValue in
                        model.setProvider(provider, isEnabled: newValue)
                    }
                }
            }
            if enabled, needsKey {
                key.padding(.leading, Self.textInset)
            }
            if enabled, provider == .claude {
                claudeLimits.padding(.leading, Self.textInset)
            }
        }
        .padding(.vertical, enabled ? 9 : 7)
        // Every row has the same "Check connection"; the group says whose it is.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.providerDisplayName(provider))
    }

    @ViewBuilder
    private var folder: some View {
        if let name = model.grantedSourceFolderName(provider) {
            HStack(spacing: 6) {
                Text("\(LedgerL10n.text("providers.folder", language)): \(name)")
                    .font(LedgerType.label(11, .regular))
                    .foregroundStyle(LedgerPalette.textMuted(scheme))
                    .lineLimit(1)
                LedgerTextLink(title: LedgerL10n.text("providers.clearFolder", language)) {
                    model.clearProviderSourceFolder(provider)
                }
            }
        } else {
            LedgerTextLink(title: LedgerL10n.text("providers.chooseFolder", language)) {
                model.chooseProviderSourceFolder(provider)
            }
        }
    }

    /// Claude Code gives its limits to its status line and nowhere else, so this row has a step of its own.
    private var claudeLimits: some View {
        let connection = model.claudeLimitConnection
        return HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(LedgerL10n.text(connection == .connected ? "connect.connected" : connection == .waiting ? "connect.waiting" : "connect.hint", language))
                .font(LedgerType.label(11, .regular))
                .foregroundStyle(LedgerPalette.textMuted(scheme))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if connection == .notConnected {
                LedgerButton(title: LedgerL10n.text("connect.copy", language)) { model.copyClaudeConnectCommand() }
            } else if !model.usesClaudeBridgeScript {
                LedgerTextLink(title: LedgerL10n.text("connect.undo", language)) { model.copyClaudeDisconnectCommand() }
            }
        }
    }

    private var key: some View {
        HStack(spacing: 8) {
            LedgerTextField(
                placeholder: LedgerL10n.text("providers.keyPlaceholder", language),
                text: Binding(
                    get: { model.apiKeyInput(for: provider) },
                    set: { model.setAPIKeyInput($0, for: provider) }
                ),
                secure: true
            )
            LedgerButton(title: LedgerL10n.text("providers.save", language)) {
                model.saveAPIKey(for: provider)
            }
            if model.hasSavedAPIKey(for: provider) {
                Text(LedgerL10n.text("providers.apiKeySaved", language))
                    .font(LedgerType.label(11, .regular))
                    .foregroundStyle(LedgerPalette.textMuted(scheme))
                LedgerTextLink(title: LedgerL10n.text("providers.delete", language)) {
                    model.deleteAPIKey(for: provider)
                }
            }
        }
    }
}

// MARK: - Alerts

struct LedgerAlertsPage: View {
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.ledgerScheme) private var scheme

    private var language: TokenPilotLanguage { model.settings.localization.language }

    private var ruleRows: [CapacityAlertVisibilityRow] {
        model.capacityAlertRows.filter { $0.kind == .capacityRule }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            LedgerPageHeader(
                title: LedgerL10n.text("tab.alerts", language),
                subtitle: LedgerL10n.text("alerts.hint", language)
            )

            LedgerFormSection(title: LedgerL10n.text("alerts.channels", language)) {
                VStack(spacing: 2) {
                    settingRow(LedgerL10n.text("alerts.global", language), \.globalNotificationsEnabled)
                    LedgerDivider()
                    settingRow(LedgerL10n.text("alerts.macOS", language), \.macOSNotificationsEnabled)
                    if model.settings.globalNotificationsEnabled && model.settings.macOSNotificationsEnabled {
                        LedgerDivider()
                        permissionRow
                    }
                    LedgerDivider()
                    settingRow(LedgerL10n.text("alerts.telegram", language), \.telegramAlertsEnabled)
                    LedgerDivider()
                    settingRow(LedgerL10n.text("alerts.discord", language), \.discordAlertsEnabled)
                    if model.isAlertsSnoozed {
                        LedgerDivider()
                        LedgerFormRow(title: LedgerL10n.text("alerts.snoozed", language)) {
                            LedgerButton(title: LedgerL10n.text("alerts.resume", language)) { model.resumeAlerts() }
                        }
                    }
                }
            }

            if model.settings.telegramAlertsEnabled {
                LedgerFormSection(title: "Telegram") {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 6) {
                            LedgerTextField(placeholder: LedgerL10n.text("alerts.telegram.token", language), text: $model.telegramTokenInput, secure: true)
                            LedgerButton(title: LedgerL10n.text("providers.save", language)) { model.saveTelegramToken() }
                            LedgerButton(title: LedgerL10n.text("alerts.sendTest", language)) { Task { await model.sendTelegramTest() } }
                        }
                        HStack(spacing: 6) {
                            LedgerTextField(
                                placeholder: LedgerL10n.text("alerts.telegram.chatID", language),
                                text: Binding(
                                    get: { model.settings.telegram.chatID },
                                    set: { newValue in
                                        var next = model.settings
                                        next.telegram.chatID = newValue
                                        model.settings = next
                                    }
                                ),
                                monospaced: true
                            )
                            LedgerTextLink(title: LedgerL10n.text("alerts.telegram.findChatID", language)) { Task { await model.findTelegramChatID() } }
                        }
                    }
                }
            }

            if model.settings.discordAlertsEnabled {
                LedgerFormSection(title: "Discord") {
                    HStack(spacing: 6) {
                        LedgerTextField(placeholder: LedgerL10n.text("alerts.discord.webhook", language), text: $model.discordWebhookInput, secure: true)
                        LedgerButton(title: LedgerL10n.text("providers.save", language)) { model.saveDiscordWebhook() }
                        LedgerButton(title: LedgerL10n.text("alerts.sendTest", language)) { Task { await model.sendDiscordTest() } }
                    }
                }
            }

            LedgerFormSection(title: LedgerL10n.text("alerts.thresholds", language)) {
                if ruleRows.isEmpty {
                    Text(LedgerL10n.text("alerts.noProviders", language))
                        .font(LedgerType.label(12))
                        .foregroundStyle(LedgerPalette.textMuted(scheme))
                } else {
                    VStack(spacing: 10) {
                        ForEach(ruleRows) { row in
                            alertRuleRow(row)
                        }
                    }
                }
            }
        }
        // The answer changes in System Settings, outside this app.
        .task { await model.updatePermissionStatus() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await model.updatePermissionStatus() }
        }
    }

    @ViewBuilder
    private var permissionRow: some View {
        let title = LedgerL10n.text("alerts.permission", language)
        switch model.settings.notificationPermissionStatus {
        case .granted:
            LedgerFormRow(title: title) {
                LedgerChip(text: LedgerL10n.text("alerts.permission.granted", language))
            }
        case .denied:
            LedgerFormRow(title: title, detail: LedgerL10n.text("alerts.permission.deniedHint", language)) {
                LedgerChip(text: LedgerL10n.text("alerts.permission.denied", language), tone: LedgerPalette.warning(scheme))
            }
        case .notRequested, .unknown:
            LedgerFormRow(title: title, detail: LedgerL10n.text("alerts.permission.requestHint", language)) {
                LedgerButton(title: LedgerL10n.text("alerts.permission.request", language)) {
                    Task { await model.requestNotificationPermission() }
                }
            }
        }
    }

    private func settingRow(_ title: String, _ keyPath: WritableKeyPath<AppSettings, Bool>) -> some View {
        LedgerFormRow(title: title) {
            LedgerSwitch(label: title, isOn: model.settings[keyPath: keyPath]) { newValue in
                var next = model.settings
                next[keyPath: keyPath] = newValue
                model.settings = next
            }
        }
    }

    private func alertRuleRow(_ row: CapacityAlertVisibilityRow) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(model.capacityAlertRowTitle(row))
                    .font(LedgerType.label(12, .medium))
                    .foregroundStyle(LedgerPalette.text(scheme))
                Text(model.capacityAlertRowSubtitle(row))
                    .font(LedgerType.label(11))
                    .foregroundStyle(LedgerPalette.textMuted(scheme))
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            HStack(spacing: 5) {
                ForEach(model.alertThresholdChoices(for: row), id: \.self) { percent in
                    let active = row.percentThresholds.contains { $0.percent == percent }
                    thresholdChip(
                        title: "\(percent)%",
                        active: active
                    ) {
                        Task { await model.toggleCapacityAlertThreshold(row: row, percent: percent) }
                    }
                }
                let resetActive = row.percentThresholds.contains { $0.isReset }
                thresholdChip(title: LedgerL10n.text("alerts.reset", language), active: resetActive) {
                    Task { await model.toggleCapacityAlertReset(row: row) }
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(model.capacityAlertRowTitle(row))
    }

    private func thresholdChip(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(LedgerType.number(10.5, active ? .semibold : .regular))
                .foregroundStyle(active ? LedgerPalette.background(scheme) : LedgerPalette.textMuted(scheme))
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(active ? LedgerPalette.text(scheme) : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(active ? Color.clear : LedgerPalette.border(scheme), lineWidth: LedgerMetrics.hairline)
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

// MARK: - Menu bar

struct LedgerMenuBarPage: View {
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.ledgerScheme) private var scheme

    private var language: TokenPilotLanguage { model.settings.localization.language }

    private var styles: [(MenuBarDisplayStyle, String)] {
        [
            (.detailed, LedgerL10n.text("menubar.style.detailed", language)),
            (.compact, LedgerL10n.text("menubar.style.compact", language)),
            (.providerMetrics, LedgerL10n.text("menubar.style.metrics", language)),
            (.iconOnly, LedgerL10n.text("menubar.style.icon", language))
        ]
    }

    private var widths: [(MenuBarWidthLimit, String)] {
        [
            (.full, LedgerL10n.text("menubar.width.full", language)),
            (.standard, LedgerL10n.text("menubar.width.standard", language)),
            (.narrow, LedgerL10n.text("menubar.width.narrow", language))
        ]
    }

    private var trends: [(MenuBarTrendStyle, String)] {
        [
            (.sparkline, LedgerL10n.text("menubar.trend.sparkline", language)),
            (.bar, LedgerL10n.text("menubar.trend.bar", language)),
            (.off, LedgerL10n.text("menubar.trend.off", language))
        ]
    }

    private var enabledProviders: [Provider] { model.settings.enabledProviders }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            LedgerPageHeader(title: LedgerL10n.text("tab.menuBar", language))

            LedgerFormSection(title: LedgerL10n.text("menubar.preview", language)) {
                Text(model.menuBarPreviewText.isEmpty ? "—" : model.menuBarPreviewText)
                    .font(LedgerType.number(13, .medium))
                    .foregroundStyle(LedgerPalette.text(scheme))
                    .lineLimit(2)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
            }

            LedgerFormSection(title: LedgerL10n.text("menubar.style", language)) {
                VStack(spacing: 2) {
                    LedgerChoiceRow(label: LedgerL10n.text("menubar.style", language), options: styles.map(\.1), selectedIndex: indexOfStyle()) { index in
                        model.setMenuBarDisplayStyle(styles[index].0)
                    }
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    LedgerDivider()
                    LedgerFormRow(title: LedgerL10n.text("menubar.grouping", language)) {
                        LedgerChoiceRow(
                            label: LedgerL10n.text("menubar.grouping", language),
                            options: [LedgerL10n.text("menubar.combined", language), LedgerL10n.text("menubar.separate", language)],
                            selectedIndex: model.settings.menuBarProviderGrouping == .separate ? 1 : 0,
                            width: 190
                        ) { index in
                            model.setMenuBarProviderGrouping(index == 0 ? .combined : .separate)
                        }
                    }
                    LedgerDivider()
                    LedgerFormRow(title: LedgerL10n.text("menubar.width", language)) {
                        LedgerChoiceRow(label: LedgerL10n.text("menubar.width", language), options: widths.map(\.1), selectedIndex: widths.firstIndex { $0.0 == model.settings.menuBarWidthLimit } ?? 1, width: 220) { index in
                            model.setMenuBarWidthLimit(widths[index].0)
                        }
                    }
                    LedgerDivider()
                    LedgerFormRow(title: LedgerL10n.text("menubar.trend", language)) {
                        LedgerChoiceRow(label: LedgerL10n.text("menubar.trend", language), options: trends.map(\.1), selectedIndex: trends.firstIndex { $0.0 == model.settings.menuBarTrendStyle } ?? 0, width: 220) { index in
                            model.setMenuBarTrendStyle(trends[index].0)
                        }
                    }
                }
            }

            LedgerFormSection {
                VStack(spacing: 2) {
                    LedgerFormRow(title: LedgerL10n.text("menubar.primary", language)) {
                        LedgerMenuPicker(
                            label: LedgerL10n.text("menubar.primary", language),
                            options: [(Optional<Provider>.none, LedgerL10n.text("menubar.highestRisk", language))] +
                                enabledProviders.map { (Optional($0), model.providerDisplayName($0)) },
                            selection: model.settings.menuBarDisplayTarget
                        ) { model.setMenuBarDisplayTarget($0) }
                    }
                    LedgerDivider()
                    LedgerFormRow(title: LedgerL10n.text("menubar.showSecondary", language)) {
                        HStack(spacing: 12) {
                            if model.settings.menuBarShowsSecondaryProvider {
                                LedgerMenuPicker(
                                    label: LedgerL10n.text("menubar.showSecondary", language),
                                    options: [(Optional<Provider>.none, "—")] +
                                        enabledProviders.filter { $0 != model.settings.menuBarDisplayTarget }.map { (Optional($0), model.providerDisplayName($0)) },
                                    selection: model.settings.menuBarSecondaryDisplayTarget
                                ) { model.setMenuBarSecondaryDisplayTarget($0) }
                            }
                            LedgerSwitch(label: LedgerL10n.text("menubar.showSecondary", language), isOn: model.settings.menuBarShowsSecondaryProvider) { model.setMenuBarShowsSecondaryProvider($0) }
                        }
                    }
                }
            }

            LedgerFormSection(title: LedgerL10n.text("menubar.metrics", language)) {
                VStack(spacing: 2) {
                    ForEach(enabledProviders) { provider in
                        LedgerFormRow(title: model.providerDisplayName(provider)) {
                            LedgerSwitch(label: model.providerDisplayName(provider), isOn: model.settings.menuBarMetricProviders.contains(provider)) {
                                model.setMenuBarMetricProvider(provider, isVisible: $0)
                            }
                        }
                    }
                }
            }

            LedgerFormSection {
                VStack(spacing: 2) {
                    LedgerFormRow(title: LedgerL10n.text("menubar.hotkey", language)) {
                        LedgerSwitch(label: LedgerL10n.text("menubar.hotkey", language), isOn: model.settings.menuBarHotkeyEnabled) { newValue in
                            var next = model.settings
                            next.menuBarHotkeyEnabled = newValue
                            model.settings = next
                        }
                    }
                    if model.settings.menuBarHotkeyEnabled {
                        LedgerDivider()
                        LedgerFormRow(title: LedgerL10n.text("menubar.hotkey.keys", language)) {
                            LedgerMenuPicker(
                                label: LedgerL10n.text("menubar.hotkey.keys", language),
                                options: GlobalShortcutPreset.allCases.map { ($0, $0.displayLabel) },
                                selection: model.settings.menuBarHotkeyPreset
                            ) { newValue in
                                var next = model.settings
                                next.menuBarHotkeyPreset = newValue
                                model.settings = next
                            }
                        }
                    }
                }
            }
        }
    }

    private func indexOfStyle() -> Int {
        styles.firstIndex { $0.0 == model.settings.menuBarDisplayStyle } ?? 0
    }
}
