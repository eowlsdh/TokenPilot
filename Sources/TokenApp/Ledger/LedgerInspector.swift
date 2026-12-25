import SwiftUI
import AppKit
import TokenCore

/// Which page the Inspector shows. It lives outside the view so an open window can be sent to a page
/// without being rebuilt, which would lose its size and anything half typed.
@MainActor
final class LedgerInspectorSelection: ObservableObject {
    @Published var tab: LedgerInspectorTab {
        didSet { if tab != .usage { lastSettingsTab = tab } }
    }
    private var lastSettingsTab: LedgerInspectorTab

    init(_ tab: LedgerInspectorTab = .usage) {
        self.tab = tab
        lastSettingsTab = tab == .usage ? .general : tab
    }

    /// `.general` is what every "Settings" button asks for, and it returns to the settings page that
    /// was open last. The other pages are asked for by name.
    func open(_ requested: LedgerInspectorTab) {
        tab = requested == .general ? lastSettingsTab : requested
    }
}

/// The separate, resizable window that now owns everything the popover used to cram into tabs:
/// usage history, provider setup, alerts, menu bar options, general preferences and privacy.
struct LedgerInspectorView: View {
    @ObservedObject var model: TokenPilotViewModel
    @ObservedObject var selection: LedgerInspectorSelection
    @Environment(\.ledgerScheme) private var scheme

    @Environment(\.ledgerHeadless) private var headless

    private var language: TokenPilotLanguage { model.settings.localization.language }

    @ViewBuilder
    private var page: some View {
        Group {
            switch selection.tab {
            case .usage: LedgerUsagePage(model: model)
            case .providers: LedgerProvidersPage(model: model)
            case .alerts: LedgerAlertsPage(model: model)
            case .menuBar: LedgerMenuBarPage(model: model)
            case .general: LedgerGeneralPage(model: model)
            case .privacy: LedgerPrivacyPage(model: model)
            }
        }
        .frame(maxWidth: LedgerMetrics.formWidth, alignment: .leading)
        .padding(.horizontal, 32)
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Rectangle()
                .fill(LedgerPalette.border(scheme))
                .frame(width: LedgerMetrics.hairline)
            VStack(spacing: 0) {
                LedgerBanner(model: model)
                if headless {
                    page
                        .frame(maxHeight: .infinity, alignment: .topLeading)
                } else {
                    ScrollView {
                        page
                    }
                    .scrollIndicators(.automatic)
                }
            }
        }
        .frame(minWidth: LedgerMetrics.inspectorMinWidth, minHeight: LedgerMetrics.inspectorMinHeight)
        .background(LedgerPalette.background(scheme))
        .environment(\.tokenPilotLanguage, language)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 1) {
            ForEach(LedgerInspectorTab.allCases) { item in
                sidebarItem(item)
            }
            Spacer(minLength: 0)
            if let updated = model.lastUpdatedText {
                Text(updated)
                    .font(LedgerType.label(11, .regular))
                    .foregroundStyle(LedgerPalette.textFaint(scheme))
                    .padding(.horizontal, 8)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 14)
        .frame(width: 184, alignment: .leading)
        .background(LedgerPalette.surface(scheme))
    }

    private func sidebarItem(_ item: LedgerInspectorTab) -> some View {
        let selected = selection.tab == item
        return Button {
            selection.tab = item
        } label: {
            HStack(spacing: 7) {
                Image(systemName: item.systemImage)
                    .font(.system(size: 13))
                    .frame(width: 20)
                    .foregroundStyle(selected ? LedgerPalette.text(scheme) : LedgerPalette.textMuted(scheme))
                Text(item.title(language))
                    .font(LedgerType.label(13, .regular))
                    .foregroundStyle(LedgerPalette.text(scheme))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .frame(height: 28)
            .background(
                RoundedRectangle(cornerRadius: LedgerMetrics.radiusControl, style: .continuous)
                    .fill(selected ? LedgerPalette.border(scheme) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - Shared inspector building blocks

struct LedgerPageHeader: View {
    @Environment(\.ledgerScheme) private var scheme
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(LedgerType.title(20, .semibold))
                .foregroundStyle(LedgerPalette.text(scheme))
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .font(LedgerType.label(12, .regular))
                    .foregroundStyle(LedgerPalette.textMuted(scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// A heading over a rule, with the rows straight on the window. Left untitled when the heading would
/// only repeat the row under it.
struct LedgerFormSection<Content: View>: View {
    @Environment(\.ledgerScheme) private var scheme
    var title: String? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title)
                    .font(LedgerType.title(13, .semibold))
                    .foregroundStyle(LedgerPalette.text(scheme))
                    .accessibilityAddTraits(.isHeader)
            }
            LedgerDivider()
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct LedgerFormRow<Content: View>: View {
    @Environment(\.ledgerScheme) private var scheme
    let title: String
    var detail: String? = nil
    @ViewBuilder var trailing: () -> Content

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(LedgerType.label(13, .regular))
                    .foregroundStyle(LedgerPalette.text(scheme))
                if let detail {
                    Text(detail)
                        .font(LedgerType.label(11))
                        .foregroundStyle(LedgerPalette.textMuted(scheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            trailing()
        }
        .padding(.vertical, 3)
        .frame(minHeight: 30)
    }
}

/// The system segmented control. `width` only sizes the headless stand-in; the real one fits its labels.
struct LedgerChoiceRow: View {
    @Environment(\.ledgerScheme) private var scheme
    @Environment(\.ledgerHeadless) private var headless
    let label: String
    let options: [String]
    let selectedIndex: Int
    var width: CGFloat? = nil
    let onSelect: (Int) -> Void

    var body: some View {
        if headless {
            HStack(spacing: 0) {
                ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                    Text(option)
                        .font(LedgerType.label(12, .regular))
                        .foregroundStyle(LedgerPalette.text(scheme))
                        .frame(maxWidth: .infinity)
                        .frame(height: 20)
                        .background(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .fill(index == selectedIndex ? LedgerPalette.borderStrong(scheme) : Color.clear)
                        )
                }
            }
            .padding(2)
            .background(
                RoundedRectangle(cornerRadius: LedgerMetrics.radiusControl, style: .continuous)
                    .fill(LedgerPalette.surfaceRaised(scheme))
            )
            .frame(width: width)
        } else {
            Picker(label, selection: Binding(get: { selectedIndex }, set: { onSelect($0) })) {
                ForEach(Array(options.enumerated()), id: \.offset) { index, option in
                    Text(option).tag(index)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
        }
    }
}

extension LedgerFormRow where Content == EmptyView {
    init(title: String, detail: String? = nil) {
        self.title = title
        self.detail = detail
        self.trailing = { EmptyView() }
    }
}

// MARK: - Usage page

struct LedgerUsagePage: View {
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.ledgerScheme) private var scheme

    private var language: TokenPilotLanguage { model.settings.localization.language }
    private var usage: AggregatedUsage { model.ledgerUsage }

    private var periodIndex: Int {
        switch model.selectedHistoryPeriod {
        case .today: return 0
        case .last7Days: return 1
        case .thisMonth: return 2
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            HStack(alignment: .top) {
                LedgerPageHeader(
                    title: LedgerL10n.text("tab.usage", language),
                    subtitle: LedgerL10n.text("usage.exportHint", language)
                )
                Spacer(minLength: 12)
                if model.dataSourceMode == .mock {
                    LedgerChip(text: "MOCK", tone: LedgerPalette.warning(scheme))
                }
            }

            LedgerChoiceRow(
                label: LedgerL10n.text("tab.usage", language),
                options: [
                    LedgerL10n.text("usage.period.today", language),
                    LedgerL10n.text("usage.period.7d", language),
                    LedgerL10n.text("usage.period.month", language)
                ],
                selectedIndex: periodIndex,
                width: 320
            ) { index in
                let period: HistoryPeriod = index == 0 ? .today : (index == 1 ? .last7Days : .thisMonth)
                model.selectHistoryPeriod(period)
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 44) {
                    usageMetric(label: LedgerL10n.text("usage.tokens", language), value: TokenPilotFormatters.compactNumber(usage.metrics.totalTokens))
                    usageMetric(label: LedgerL10n.text("usage.cost", language), value: model.formattedCost(usage.metrics.estimatedCostUSD))
                    usageMetric(label: LedgerL10n.text("usage.requests", language), value: TokenPilotFormatters.compactNumber(usage.metrics.requestCount))
                }
                HStack(spacing: 18) {
                    breakdown(LedgerL10n.text("usage.input", language), usage.metrics.inputTokens)
                    breakdown(LedgerL10n.text("usage.output", language), usage.metrics.outputTokens)
                    breakdown(LedgerL10n.text("usage.cache", language), usage.metrics.cacheTokens)
                }
            }

            LedgerDailyBars(bars: usage.sevenDayBars, language: language)

            // Otherwise the days before the first record read as days without use.
            if let start = model.historyCoverageStart {
                Text(LedgerL10n.format("usage.coverage", language, LocalizedDateLabels.dayAndTime(for: start, language: language)))
                    .font(LedgerType.label(11, .regular))
                    .foregroundStyle(LedgerPalette.textMuted(scheme))
                    .padding(.top, -16)
            }

            if usage.modelBreakdown.isEmpty {
                Text(LedgerL10n.text("usage.empty", language))
                    .font(LedgerType.label(12))
                    .foregroundStyle(LedgerPalette.textMuted(scheme))
            } else {
                LedgerFormSection(title: LedgerL10n.text("usage.byModel", language)) {
                    VStack(spacing: 8) {
                        ForEach(usage.modelBreakdown.prefix(10)) { share in
                            LedgerShareRow(
                                title: share.model,
                                subtitle: model.providerDisplayName(share.provider),
                                tokens: share.tokens,
                                percent: share.tokenPercent,
                                cost: share.estimatedCostUSD.map { model.formattedCost($0) },
                                color: LedgerPalette.meter(scheme)
                            )
                        }
                    }
                }
                if !usage.providerShare.isEmpty {
                    LedgerFormSection(title: LedgerL10n.text("usage.byProvider", language)) {
                        VStack(spacing: 8) {
                            ForEach(usage.providerShare.filter { $0.tokens > 0 }) { share in
                                LedgerShareRow(
                                    title: model.providerDisplayName(share.provider),
                                    subtitle: nil,
                                    tokens: share.tokens,
                                    percent: share.percent,
                                    cost: nil,
                                    color: LedgerPalette.meter(scheme)
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    private func usageMetric(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(LedgerType.label(11))
                .foregroundStyle(LedgerPalette.textMuted(scheme))
            Text(value)
                .font(LedgerType.number(24, .semibold))
                .foregroundStyle(LedgerPalette.text(scheme))
        }
    }

    private func breakdown(_ label: String, _ value: Int) -> some View {
        HStack(spacing: 6) {
            Text(label)
                .font(LedgerType.label(11))
                .foregroundStyle(LedgerPalette.textMuted(scheme))
            Text(TokenPilotFormatters.compactNumber(value))
                .font(LedgerType.number(11, .medium))
                .foregroundStyle(LedgerPalette.text(scheme))
        }
    }
}

struct LedgerDailyBars: View {
    @Environment(\.ledgerScheme) private var scheme
    let bars: [DailyUsageBar]
    let language: TokenPilotLanguage

    var body: some View {
        let maxTokens = max(bars.map(\.tokens).max() ?? 0, 1)
        LedgerFormSection(title: LedgerL10n.text("usage.period.7d", language)) {
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(bars) { bar in
                    VStack(spacing: 5) {
                        Spacer(minLength: 0)
                        if bar.tokens > 0 {
                            Text(TokenPilotFormatters.compactNumber(bar.tokens))
                                .font(LedgerType.number(10, .regular))
                                .foregroundStyle(LedgerPalette.textMuted(scheme))
                        }
                        Rectangle()
                            .fill(bar.tokens > 0 ? LedgerPalette.meter(scheme) : LedgerPalette.border(scheme))
                            .frame(width: 28, height: max(1, CGFloat(Double(bar.tokens) / Double(maxTokens)) * 84))
                        Text(LocalizedDateLabels.weekday(englishAbbreviation: bar.dayLabel, language: language))
                            .font(LedgerType.label(11, .regular))
                            .foregroundStyle(LedgerPalette.textMuted(scheme))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 128, alignment: .bottom)
            .accessibilityHidden(true)
        }
    }
}

struct LedgerShareRow: View {
    @Environment(\.ledgerScheme) private var scheme
    let title: String
    let subtitle: String?
    let tokens: Int
    let percent: Int
    let cost: String?
    let color: Color

    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(LedgerType.label(12, .medium))
                    .foregroundStyle(LedgerPalette.text(scheme))
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(LedgerType.label(10))
                        .foregroundStyle(LedgerPalette.textFaint(scheme))
                        .lineLimit(1)
                }
            }
            .frame(minWidth: 150, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(LedgerPalette.border(scheme).opacity(0.45)).frame(height: 4)
                    Capsule().fill(color).frame(width: max(geo.size.width * CGFloat(percent) / 100.0, 2), height: 4)
                }
                .frame(height: 4)
                .frame(maxHeight: .infinity)
            }
            .frame(height: 16)
            Text(TokenPilotFormatters.compactNumber(tokens))
                .font(LedgerType.number(11, .medium))
                .foregroundStyle(LedgerPalette.text(scheme))
                .frame(width: 64, alignment: .trailing)
            Text("\(percent)%")
                .font(LedgerType.number(11, .medium))
                .foregroundStyle(LedgerPalette.textMuted(scheme))
                .frame(width: 40, alignment: .trailing)
            if let cost {
                Text(cost)
                    .font(LedgerType.number(11, .medium))
                    .foregroundStyle(LedgerPalette.textMuted(scheme))
                    .frame(width: 62, alignment: .trailing)
            }
        }
    }
}

// MARK: - General page

struct LedgerGeneralPage: View {
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.ledgerScheme) private var scheme

    private var language: TokenPilotLanguage { model.settings.localization.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            LedgerPageHeader(title: LedgerL10n.text("tab.general", language))

            LedgerFormSection {
                VStack(spacing: 2) {
                    LedgerFormRow(title: LedgerL10n.text("general.language", language)) {
                        LedgerMenuPicker(
                            label: LedgerL10n.text("general.language", language),
                            options: TokenPilotLanguage.allCases.map { lang in
                                (lang, lang == .system ? LedgerL10n.text("general.language.system", language) : lang.displayName)
                            },
                            selection: model.settings.localization.language
                        ) { newValue in
                            var settings = model.settings
                            settings.localization.language = newValue
                            model.settings = settings
                        }
                    }
                    LedgerDivider()
                    LedgerFormRow(title: LedgerL10n.text("general.launchAtLogin", language)) {
                        LedgerSwitch(label: LedgerL10n.text("general.launchAtLogin", language), isOn: model.settings.launchAtLogin) {
                            model.setLaunchAtLogin($0)
                        }
                    }
                    LedgerDivider()
                    LedgerFormRow(title: LedgerL10n.text("general.refreshInterval", language)) {
                        LedgerMenuPicker(
                            label: LedgerL10n.text("general.refreshInterval", language),
                            options: [30, 60, 120, 300, 600, 900].map { seconds in
                                (seconds, LedgerL10n.format("general.refreshIntervalValue", language, seconds))
                            },
                            selection: model.settings.refreshIntervalSeconds
                        ) { newValue in
                            var settings = model.settings
                            settings.refreshIntervalSeconds = newValue
                            model.settings = settings
                        }
                    }
                    LedgerDivider()
                    LedgerFormRow(title: LedgerL10n.text("general.percentDisplay", language)) {
                        LedgerChoiceRow(
                            label: LedgerL10n.text("general.percentDisplay", language),
                            options: [
                                LedgerL10n.text("general.percentRemaining", language),
                                LedgerL10n.text("general.percentUsed", language)
                            ],
                            selectedIndex: model.settings.capacityPercentDisplay == .used ? 1 : 0,
                            width: 210
                        ) { index in
                            var next = model.settings
                            next.capacityPercentDisplay = index == 1 ? .used : .remaining
                            model.settings = next
                        }
                    }
                    LedgerDivider()
                    LedgerFormRow(title: LedgerL10n.text("general.currency", language)) {
                        LedgerMenuPicker(
                            label: LedgerL10n.text("general.currency", language),
                            options: DisplayCurrency.allCases.map { ($0, $0.pickerLabel) },
                            selection: model.settings.displayCurrency
                        ) { newValue in
                            var settings = model.settings
                            settings.displayCurrency = newValue
                            model.settings = settings
                        }
                    }
                }
            }

            LedgerFormSection(title: LedgerL10n.text("general.advanced", language)) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(LedgerL10n.text("general.legacyHint", language))
                        .font(LedgerType.label(11))
                        .foregroundStyle(LedgerPalette.textMuted(scheme))
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        LedgerButton(title: LedgerL10n.text("general.legacySettings", language)) {
                            model.onOpenLegacySettings?()
                        }
                        LedgerButton(title: LedgerL10n.text("general.legacyHistory", language)) {
                            model.onOpenLegacyHistory?()
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Privacy page

struct LedgerPrivacyPage: View {
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.ledgerScheme) private var scheme

    private var language: TokenPilotLanguage { model.settings.localization.language }

    /// The sandboxed build has none of the opt-in lookups, so it can say "never" where the other says "by default".
    private var statements: [String] {
        model.isSandboxedRuntime
            ? ["reads", "ageRangeSandboxed", "neverSandboxed", "networkSandboxed", "telemetry"]
            : ["reads", "never", "optIn", "network", "telemetry"]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            LedgerPageHeader(title: LedgerL10n.text("tab.privacy", language), subtitle: LedgerL10n.text("privacy.title", language))

            LedgerFormSection {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(statements, id: \.self) { item in
                        Text(LedgerL10n.text("privacy.\(item)", language))
                            .font(LedgerType.label(13, .regular))
                            .lineSpacing(3)
                            .foregroundStyle(LedgerPalette.text(scheme))
                            .fixedSize(horizontal: false, vertical: true)
                        if item != "telemetry" { LedgerDivider() }
                    }
                }
            }

            LedgerFormSection {
                VStack(spacing: 2) {
                    LedgerFormRow(title: LedgerL10n.text("privacy.sample", language), detail: LedgerL10n.text("privacy.sampleHint", language)) {
                        LedgerSwitch(label: LedgerL10n.text("privacy.sample", language), isOn: model.settings.showMockDataWhenDisconnected) { newValue in
                            var next = model.settings
                            next.showMockDataWhenDisconnected = newValue
                            model.settings = next
                        }
                    }
                    LedgerDivider()
                    LedgerFormRow(title: LedgerL10n.text("privacy.version", language)) {
                        Text(model.appVersionText)
                            .font(LedgerType.number(12, .medium))
                            .foregroundStyle(LedgerPalette.textMuted(scheme))
                    }
                }
            }
            HStack(spacing: 8) {
                LedgerButton(title: LedgerL10n.text("privacy.dataFolder", language)) {
                    let url = FileUsageHistoryStorage.defaultDirectory.deletingLastPathComponent()
                    // Written on the first save. Before that Finder would have nothing to show.
                    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
                LedgerButton(title: LedgerL10n.text("privacy.policy", language)) {
                    guard let url = URL(string: "https://github.com/eowlsdh/TokenPilot/blob/main/docs/PRIVACY.md") else { return }
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
}
