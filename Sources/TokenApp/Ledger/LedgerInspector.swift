import SwiftUI
import AppKit
import TokenCore

/// Which page the Inspector shows. It lives outside the view so an open window can be sent to a page
/// without being rebuilt, which would lose its size and anything half typed.
@MainActor
final class LedgerInspectorSelection: ObservableObject {
    @Published var tab: LedgerInspectorTab

    init(_ tab: LedgerInspectorTab = .usage) {
        self.tab = tab
    }

    /// `.general` is what every "Settings" button asks for, and it returns to the settings page that
    /// was open last. The other pages are asked for by name.
    func open(_ requested: LedgerInspectorTab) {
        if requested == .general, tab != .usage { return }
        tab = requested
    }
}

/// The separate, resizable window that now owns everything the popover used to cram into tabs:
/// usage history, provider setup, alerts, menu bar options, general preferences and privacy.
struct LedgerInspectorView: View {
    @ObservedObject var model: TokenPilotViewModel
    @ObservedObject var selection: LedgerInspectorSelection
    @Environment(\.colorScheme) private var scheme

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
        .padding(24)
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
        .frame(minWidth: 860, minHeight: 560)
        .background(LedgerPalette.background(scheme))
        .environment(\.tokenPilotLanguage, language)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                if let mark = ProviderMarkAsset.appMark {
                    Image(nsImage: mark).resizable().frame(width: 22, height: 22)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text("TokenPilot")
                        .font(LedgerType.title(13, .semibold))
                        .foregroundStyle(LedgerPalette.text(scheme))
                    Text("v\(model.appVersionText)")
                        .font(LedgerType.number(10, .medium))
                        .foregroundStyle(LedgerPalette.textFaint(scheme))
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 18)
            .padding(.bottom, 14)

            ForEach(LedgerInspectorTab.allCases) { item in
                sidebarItem(item)
            }
            Spacer(minLength: 0)
            if let updated = model.lastUpdatedText {
                Text(updated)
                    .font(LedgerType.label(10))
                    .foregroundStyle(LedgerPalette.textFaint(scheme))
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
            }
        }
        .frame(width: 196, alignment: .leading)
        .background(LedgerPalette.surface(scheme).opacity(0.5))
    }

    private func sidebarItem(_ item: LedgerInspectorTab) -> some View {
        let selected = selection.tab == item
        return Button {
            selection.tab = item
        } label: {
            HStack(spacing: 8) {
                Rectangle()
                    .fill(selected ? LedgerPalette.accent(scheme) : Color.clear)
                    .frame(width: 2, height: 16)
                Image(systemName: item.systemImage)
                    .font(.system(size: 12, weight: .medium))
                    .frame(width: 16)
                Text(item.title(language))
                    .font(LedgerType.label(12, selected ? .semibold : .regular))
                Spacer(minLength: 0)
            }
            .foregroundStyle(selected ? LedgerPalette.text(scheme) : LedgerPalette.textMuted(scheme))
            .padding(.vertical, 7)
            .padding(.trailing, 10)
            .background(selected ? LedgerPalette.surfaceRaised(scheme) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Shared inspector building blocks

struct LedgerPageHeader: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(LedgerType.title(20, .semibold))
                .foregroundStyle(LedgerPalette.text(scheme))
            if let subtitle {
                Text(subtitle)
                    .font(LedgerType.label(12))
                    .foregroundStyle(LedgerPalette.textMuted(scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.bottom, 12)
    }
}

struct LedgerFormSection<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(LedgerType.label(11, .semibold))
                .foregroundStyle(LedgerPalette.textMuted(scheme))
            LedgerPanel(padding: 14) {
                content()
            }
        }
    }
}

struct LedgerFormRow<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    var detail: String? = nil
    @ViewBuilder var trailing: () -> Content

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(LedgerType.label(12.5))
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
        .padding(.vertical, 4)
    }
}

/// Index-based segmented choice. Selected state is text + plate, never colour alone.
struct LedgerChoiceRow: View {
    @Environment(\.colorScheme) private var scheme
    let options: [String]
    let selectedIndex: Int
    let onSelect: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.offset) { index, label in
                let selected = index == selectedIndex
                Button {
                    onSelect(index)
                } label: {
                    Text(label)
                        .font(LedgerType.label(11.5, selected ? .semibold : .regular))
                        .foregroundStyle(selected ? LedgerPalette.text(scheme) : LedgerPalette.textMuted(scheme))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity)
                        .background(selected ? LedgerPalette.surfaceRaised(scheme) : Color.clear)
                        .overlay(
                            RoundedRectangle(cornerRadius: 5, style: .continuous)
                                .stroke(selected ? LedgerPalette.borderStrong(scheme) : Color.clear, lineWidth: LedgerMetrics.hairline)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: LedgerMetrics.radiusControl, style: .continuous)
                .fill(LedgerPalette.surface(scheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: LedgerMetrics.radiusControl, style: .continuous)
                .stroke(LedgerPalette.border(scheme), lineWidth: LedgerMetrics.hairline)
        )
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
    @Environment(\.colorScheme) private var scheme

    private var language: TokenPilotLanguage { model.settings.localization.language }
    private var usage: AggregatedUsage { model.historyUsage }

    private var periodIndex: Int {
        switch model.selectedHistoryPeriod {
        case .today: return 0
        case .last7Days: return 1
        case .thisMonth: return 2
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            LedgerPageHeader(
                title: LedgerL10n.text("tab.usage", language),
                subtitle: LedgerL10n.text("usage.exportHint", language)
            )

            LedgerChoiceRow(
                options: [
                    LedgerL10n.text("usage.period.today", language),
                    LedgerL10n.text("usage.period.7d", language),
                    LedgerL10n.text("usage.period.month", language)
                ],
                selectedIndex: periodIndex
            ) { index in
                let period: HistoryPeriod = index == 0 ? .today : (index == 1 ? .last7Days : .thisMonth)
                model.selectHistoryPeriod(period)
            }
            .frame(maxWidth: 320)

            LedgerPanel(padding: 16) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .top, spacing: 0) {
                        usageMetric(label: LedgerL10n.text("usage.tokens", language), value: TokenPilotFormatters.compactNumber(usage.metrics.totalTokens))
                        metricDivider
                        usageMetric(label: LedgerL10n.text("usage.cost", language), value: model.formattedCost(usage.metrics.estimatedCostUSD))
                        metricDivider
                        usageMetric(label: LedgerL10n.text("usage.requests", language), value: TokenPilotFormatters.compactNumber(usage.metrics.requestCount))
                    }
                    LedgerDivider()
                    HStack(spacing: 18) {
                        breakdownChip(LedgerL10n.text("usage.input", language), usage.metrics.inputTokens)
                        breakdownChip(LedgerL10n.text("usage.output", language), usage.metrics.outputTokens)
                        breakdownChip(LedgerL10n.text("usage.cache", language), usage.metrics.cacheTokens)
                    }
                }
            }

            LedgerDailyBars(bars: usage.sevenDayBars, language: language)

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
                                color: LedgerPalette.accent(scheme)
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
                                    color: LedgerPalette.accent(scheme)
                                )
                            }
                        }
                    }
                }
            }
        }
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(LedgerPalette.border(scheme))
            .frame(width: LedgerMetrics.hairline, height: 40)
            .padding(.horizontal, 20)
    }

    private func usageMetric(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(LedgerType.label(11))
                .foregroundStyle(LedgerPalette.textMuted(scheme))
            Text(value)
                .font(LedgerType.number(22, .semibold))
                .foregroundStyle(LedgerPalette.text(scheme))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func breakdownChip(_ label: String, _ value: Int) -> some View {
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
    @Environment(\.colorScheme) private var scheme
    let bars: [DailyUsageBar]
    let language: TokenPilotLanguage

    var body: some View {
        let maxTokens = max(bars.map(\.tokens).max() ?? 0, 1)
        LedgerFormSection(title: LedgerL10n.text("usage.period.7d", language)) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .bottom, spacing: 6) {
                    ForEach(Array(bars.enumerated()), id: \.element.id) { _, bar in
                        VStack(spacing: 4) {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(bar.tokens > 0 ? LedgerPalette.accent(scheme).opacity(0.85) : LedgerPalette.border(scheme).opacity(0.6))
                                .frame(height: max(2, CGFloat(Double(bar.tokens) / Double(maxTokens)) * 76))
                            Text(bar.dayLabel)
                                .font(LedgerType.label(9.5))
                                .foregroundStyle(LedgerPalette.textFaint(scheme))
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 100, alignment: .bottom)
                .accessibilityHidden(true)
            }
        }
    }
}

struct LedgerShareRow: View {
    @Environment(\.colorScheme) private var scheme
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
    @Environment(\.colorScheme) private var scheme

    private var language: TokenPilotLanguage { model.settings.localization.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            LedgerPageHeader(title: LedgerL10n.text("tab.general", language), subtitle: LedgerL10n.text("general.backgroundNote", language))

            LedgerFormSection(title: LedgerL10n.text("tab.general", language)) {
                VStack(spacing: 2) {
                    LedgerFormRow(title: LedgerL10n.text("general.language", language)) {
                        LedgerMenuPicker(
                            options: TokenPilotLanguage.allCases.map { lang in
                                (lang, lang == .system ? LedgerL10n.text("general.language.system", language) : lang.displayName)
                            },
                            selection: model.settings.localization.language
                        ) { newValue in
                            var settings = model.settings
                            settings.localization.language = newValue
                            model.settings = settings
                        }
                        .frame(width: 170)
                    }
                    LedgerDivider()
                    LedgerFormRow(title: LedgerL10n.text("general.launchAtLogin", language)) {
                        LedgerSwitch(isOn: model.settings.launchAtLogin, help: LedgerL10n.text("general.launchAtLogin", language)) {
                            model.setLaunchAtLogin($0)
                        }
                    }
                    LedgerDivider()
                    LedgerFormRow(title: LedgerL10n.text("general.refreshInterval", language)) {
                        LedgerMenuPicker(
                            options: [30, 60, 120, 300, 900].map { seconds in
                                (seconds, LedgerL10n.format("general.refreshIntervalValue", language, seconds))
                            },
                            selection: model.settings.refreshIntervalSeconds
                        ) { newValue in
                            var settings = model.settings
                            settings.refreshIntervalSeconds = newValue
                            model.settings = settings
                        }
                        .frame(width: 120)
                    }
                    LedgerDivider()
                    LedgerFormRow(title: LedgerL10n.text("general.percentDisplay", language)) {
                        LedgerChoiceRow(
                            options: [
                                LedgerL10n.text("general.percentRemaining", language),
                                LedgerL10n.text("general.percentUsed", language)
                            ],
                            selectedIndex: model.settings.capacityPercentDisplay == .used ? 1 : 0
                        ) { index in
                            var next = model.settings
                            next.capacityPercentDisplay = index == 1 ? .used : .remaining
                            model.settings = next
                        }
                        .frame(width: 210)
                    }
                    LedgerDivider()
                    LedgerFormRow(title: LedgerL10n.text("general.currency", language)) {
                        LedgerMenuPicker(
                            options: DisplayCurrency.allCases.map { ($0, $0.pickerLabel) },
                            selection: model.settings.displayCurrency
                        ) { newValue in
                            var settings = model.settings
                            settings.displayCurrency = newValue
                            model.settings = settings
                        }
                        .frame(width: 130)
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
    @Environment(\.colorScheme) private var scheme

    private var language: TokenPilotLanguage { model.settings.localization.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            LedgerPageHeader(title: LedgerL10n.text("tab.privacy", language), subtitle: LedgerL10n.text("privacy.title", language))

            LedgerPanel(padding: 16) {
                VStack(alignment: .leading, spacing: 10) {
                    bullet(LedgerL10n.text("privacy.reads", language))
                    bullet(LedgerL10n.text("privacy.never", language))
                    bullet(LedgerL10n.text("privacy.optIn", language))
                    bullet(LedgerL10n.text("privacy.network", language))
                    bullet(LedgerL10n.text("privacy.telemetry", language))
                }
            }

            LedgerFormRow(title: LedgerL10n.text("privacy.version", language)) {
                Text(model.appVersionText)
                    .font(LedgerType.number(12, .medium))
                    .foregroundStyle(LedgerPalette.textMuted(scheme))
            }
            LedgerButton(title: LedgerL10n.text("privacy.dataFolder", language)) {
                let url = FileManager.default.homeDirectoryForCurrentUser
                    .appendingPathComponent("Library/Application Support/TokenPilot", isDirectory: true)
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Rectangle()
                .fill(LedgerPalette.textFaint(scheme))
                .frame(width: 4, height: 4)
                .offset(y: -2)
            Text(text)
                .font(LedgerType.label(12))
                .foregroundStyle(LedgerPalette.text(scheme))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
