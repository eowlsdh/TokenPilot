import SwiftUI
import AppKit
import TokenCore

enum LedgerInspectorTab: String, CaseIterable, Identifiable {
    case usage
    case providers
    case alerts
    case menuBar
    case general
    case privacy

    var id: String { rawValue }

    func title(_ language: TokenPilotLanguage) -> String {
        LedgerL10n.text("tab.\(rawValue)", language)
    }

    var systemImage: String {
        switch self {
        case .usage: return "chart.bar"
        case .providers: return "square.stack.3d.up"
        case .alerts: return "bell"
        case .menuBar: return "menubar.rectangle"
        case .general: return "gearshape"
        case .privacy: return "lock"
        }
    }
}

/// The popover. One column: the most constrained window, the provider ledger, today's numbers.
/// History and settings deliberately live in a separate window (LedgerInspectorView).
struct LedgerRootView: View {
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.colorScheme) private var scheme
    @State private var expanded: Set<Provider>

    init(model: TokenPilotViewModel, expanded: Set<Provider> = []) {
        self.model = model
        _expanded = State(initialValue: expanded)
    }

    private var language: TokenPilotLanguage { model.settings.localization.language }

    private var board: LedgerBoard {
        LedgerBoard.build(
            snapshots: model.snapshots,
            assessments: model.capacityAssessments,
            presentations: model.capacityPresentations,
            errors: model.capacityRefreshErrors,
            enabledProviders: model.settings.enabledProviders,
            percentDisplay: model.settings.capacityPercentDisplay,
            language: language,
            now: model.menuBarNowForLedger
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            LedgerDivider()
            LedgerBanner(model: model)
            content
            LedgerDivider()
            footer
        }
        .frame(width: LedgerMetrics.popoverWidth, height: growsToFit ? nil : LedgerMetrics.popoverHeight)
        .background(LedgerPalette.background(scheme))
        .environment(\.tokenPilotLanguage, language)
        .overlay { hiddenShortcuts }
        .accessibilityElement(children: .contain)
    }

    /// ⌘R refresh, ⌘, settings — the two shortcuts a menu bar utility must keep.
    private var hiddenShortcuts: some View {
        ZStack {
            Button(action: { Task { await model.refresh(reason: .manual) } }) { EmptyView() }
                .keyboardShortcut("r", modifiers: .command)
                .accessibilityHidden(true)
            Button(action: { model.onOpenLedgerInspector?(.general) }) { EmptyView() }
                .keyboardShortcut(",", modifiers: .command)
                .accessibilityHidden(true)
        }
        // An empty button still draws its bezel, and still takes clicks.
        .frame(width: 0, height: 0)
        .hidden()
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 8) {
            if let mark = ProviderMarkAsset.appMark {
                Image(nsImage: mark)
                    .resizable()
                    .frame(width: 18, height: 18)
            }
            Text("TokenPilot")
                .font(LedgerType.title(13, .semibold))
                .foregroundStyle(LedgerPalette.text(scheme))
            if model.dataSourceMode == .mock {
                LedgerChip(text: "MOCK", tone: LedgerPalette.warning(scheme))
            }
            Spacer(minLength: 0)
            if let updated = model.lastUpdatedText {
                Text(updated)
                    .font(LedgerType.label(11))
                    .foregroundStyle(LedgerPalette.textMuted(scheme))
                    .lineLimit(1)
            }
            LedgerIconButton(
                systemName: "arrow.clockwise",
                help: LedgerL10n.text("board.refresh", language),
                isSpinning: model.isRefreshing
            ) {
                Task { await model.refresh(reason: .manual) }
            }
            LedgerIconButton(
                systemName: "slider.horizontal.3",
                help: LedgerL10n.text("board.settings", language)
            ) {
                model.onOpenLedgerInspector?(.general)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
    }

    // MARK: Content

    @Environment(\.ledgerHeadless) private var headless

    /// A render cannot scroll, so with rows open it grows to show all of them.
    private var growsToFit: Bool { headless && !expanded.isEmpty }

    @ViewBuilder
    private var content: some View {
        let board = self.board
        if board.isEmpty && !model.isRefreshing {
            emptyState
        } else if growsToFit {
            boardBody(board)
        } else if headless {
            GeometryReader { geo in
                boardBody(board)
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                    .clipped()
            }
        } else {
            ScrollView {
                boardBody(board)
            }
            .scrollIndicators(.never)
        }
    }

    private func boardBody(_ board: LedgerBoard) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let binding = board.binding {
                LedgerHeroCard(window: binding, model: model, now: board.now)
            }
            if !board.providers.isEmpty {
                providerSection(board)
            }
            todayStrip
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Spacer()
            Text(LedgerL10n.text("board.noProviders", language))
                .font(LedgerType.title(14, .semibold))
                .foregroundStyle(LedgerPalette.text(scheme))
            Text(LedgerL10n.text("board.noProvidersHint", language))
                .font(LedgerType.label(12))
                .foregroundStyle(LedgerPalette.textMuted(scheme))
                .fixedSize(horizontal: false, vertical: true)
            LedgerButton(title: LedgerL10n.text("board.openProviders", language), isPrimary: true) {
                model.onOpenLedgerInspector?(.providers)
            }
            .padding(.top, 4)
            Spacer()
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func providerSection(_ board: LedgerBoard) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            LedgerSectionHeader(title: LedgerL10n.text("board.providers", language)) {
                Text("\(board.providers.count)")
                    .font(LedgerType.number(11, .medium))
                    .foregroundStyle(LedgerPalette.textFaint(scheme))
            }
            LedgerPanel(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(board.providers.enumerated()), id: \.element.id) { index, provider in
                        LedgerProviderRow(
                            provider: provider,
                            binding: board.binding,
                            model: model,
                            now: board.now,
                            isExpanded: expanded.contains(provider.provider),
                            onToggle: { toggle(provider.provider) }
                        )
                        if index < board.providers.count - 1 {
                            LedgerDivider().padding(.leading, 44)
                        }
                    }
                }
            }
        }
    }

    private var todayStrip: some View {
        let metrics = model.overviewUsage.metrics
        return HStack(spacing: 10) {
            Text(LedgerL10n.text("board.today", language))
                .font(LedgerType.label(11, .semibold))
                .foregroundStyle(LedgerPalette.textMuted(scheme))
            Text("\(TokenPilotFormatters.compactNumber(metrics.totalTokens)) \(LedgerL10n.text("board.tok", language))")
                .font(LedgerType.number(11, .medium))
                .foregroundStyle(LedgerPalette.text(scheme))
            if let cache = LedgerBoard.todayMetrics(from: model.overviewUsage).cachePercent {
                Text("\(LedgerL10n.text("board.cache", language)) \(cache)%")
                    .font(LedgerType.number(11, .medium))
                    .foregroundStyle(LedgerPalette.textMuted(scheme))
            }
            Spacer(minLength: 0)
            Text(model.formattedCost(metrics.estimatedCostUSD))
                .font(LedgerType.number(11, .medium))
                .foregroundStyle(LedgerPalette.text(scheme))
        }
        .padding(.horizontal, 2)
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 12) {
            LedgerTextLink(title: LedgerL10n.text("board.history", language)) {
                model.onOpenLedgerInspector?(.usage)
            }
            Spacer(minLength: 0)
            Text(LedgerL10n.text("board.legendElapsed", language))
                .font(LedgerType.label(10))
                .foregroundStyle(LedgerPalette.textFaint(scheme))
                .lineLimit(1)
            LedgerTextLink(title: LedgerL10n.text("board.settings", language)) {
                model.onOpenLedgerInspector?(.general)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 34)
    }

    private func toggle(_ provider: Provider) {
        if expanded.contains(provider) {
            expanded.remove(provider)
        } else {
            expanded.insert(provider)
        }
    }
}

/// Text-only link button used in the footer.
struct LedgerTextLink: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(LedgerType.label(11, .medium))
                .foregroundStyle(hovered ? LedgerPalette.text(scheme) : LedgerPalette.textMuted(scheme))
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}

// MARK: - Hero

/// The one loud element: the window that will stop the user first.
struct LedgerHeroCard: View {
    @Environment(\.colorScheme) private var scheme
    let window: LedgerWindow
    @ObservedObject var model: TokenPilotViewModel
    let now: Date

    private var language: TokenPilotLanguage { model.settings.localization.language }

    var body: some View {
        LedgerPanel(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(LedgerL10n.text("board.constrained", language))
                        .font(LedgerType.label(11, .semibold))
                        .foregroundStyle(LedgerPalette.textMuted(scheme))
                    Spacer(minLength: 0)
                    LedgerChip(
                        text: window.source.label(language),
                        tone: window.source == .providerReported ? LedgerPalette.accent(scheme) : LedgerPalette.textMuted(scheme)
                    )
                    if window.freshness == .stale {
                        LedgerChip(text: LedgerL10n.text("fresh.stale", language), tone: LedgerPalette.warning(scheme))
                    }
                }

                HStack(spacing: 8) {
                    LedgerMark(provider: window.provider, size: 20)
                    Text("\(model.providerDisplayName(window.provider)) · \(window.label)")
                        .font(LedgerType.title(13, .semibold))
                        .foregroundStyle(LedgerPalette.text(scheme))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    if let reset = window.resetText(language: language, now: now) {
                        Text(reset)
                            .font(LedgerType.label(11))
                            .foregroundStyle(LedgerPalette.textMuted(scheme))
                    }
                }

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(window.shownPercent(model.settings.capacityPercentDisplay) ?? 0)")
                        .font(LedgerType.number(42, .bold))
                        .foregroundStyle(LedgerPalette.risk(window.risk, scheme))
                        .contentTransition(.numericText())
                    Text("%")
                        .font(LedgerType.number(18, .semibold))
                        .foregroundStyle(LedgerPalette.risk(window.risk, scheme))
                    Text(LedgerL10n.text(model.settings.capacityPercentDisplay == .used ? "board.used" : "board.remaining", language))
                        .font(LedgerType.title(13, .medium))
                        .foregroundStyle(LedgerPalette.textMuted(scheme))
                    Spacer(minLength: 0)
                }

                LedgerBar(
                    fraction: window.fillFraction(model.settings.capacityPercentDisplay),
                    elapsedFraction: window.elapsedFraction(now: now),
                    color: LedgerPalette.risk(window.risk, scheme),
                    height: 6
                )

                if let sentence = window.paceSentence(language: language, now: now) {
                    Text(sentence)
                        .font(LedgerType.label(12))
                        .foregroundStyle(LedgerPalette.textMuted(scheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

// MARK: - Provider row

struct LedgerProviderRow: View {
    @Environment(\.colorScheme) private var scheme
    let provider: LedgerProvider
    let binding: LedgerWindow?
    @ObservedObject var model: TokenPilotViewModel
    let now: Date
    let isExpanded: Bool
    let onToggle: () -> Void
    @State private var hovered = false

    private var language: TokenPilotLanguage { model.settings.localization.language }
    private var percentDisplay: CapacityPercentDisplay { model.settings.capacityPercentDisplay }

    var body: some View {
        VStack(spacing: 0) {
            Button(action: onToggle) {
                row
            }
            .buttonStyle(.plain)
            .background(hovered ? LedgerPalette.fill(scheme).opacity(0.5) : Color.clear)
            .onHover { hovered = $0 }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilityLine)
            .accessibilityValue(isExpanded ? LedgerL10n.text("board.collapse", language) : LedgerL10n.text("board.expand", language))

            if isExpanded {
                detail
                    .padding(.bottom, 12)
                    .transition(.opacity)
            }
        }
    }

    private var accessibilityLine: String {
        guard let worst = provider.worst else {
            return model.providerDisplayName(provider.provider)
        }
        let shown = worst.shownPercent(percentDisplay) ?? 0
        let unit = LedgerL10n.text(percentDisplay == .used ? "board.used" : "board.remaining", language)
        return "\(model.providerDisplayName(provider.provider)), \(worst.label), \(shown)% \(unit)"
    }

    private var row: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                LedgerMark(provider: provider.provider, size: 18)
                Text(model.providerDisplayName(provider.provider))
                    .font(LedgerType.title(13, .semibold))
                    .foregroundStyle(LedgerPalette.text(scheme))
                    .lineLimit(1)
                if provider.isStale {
                    LedgerChip(text: LedgerL10n.text("fresh.stale", language), tone: LedgerPalette.warning(scheme))
                }
                Spacer(minLength: 0)
                if let worst = provider.worst {
                    Text("\(worst.shownPercent(percentDisplay) ?? 0)%")
                        .font(LedgerType.number(14, .semibold))
                        .foregroundStyle(LedgerPalette.risk(worst.risk, scheme))
                    Text(worst.label)
                        .font(LedgerType.label(11))
                        .foregroundStyle(LedgerPalette.textMuted(scheme))
                } else if let value = provider.valueWindows.first, let text = value.valueText {
                    Text(value.label)
                        .font(LedgerType.label(11))
                        .foregroundStyle(LedgerPalette.textMuted(scheme))
                    Text(text)
                        .font(LedgerType.number(12, .medium))
                        .foregroundStyle(LedgerPalette.text(scheme))
                } else if let tokens = provider.snapshot?.todayTokens, tokens > 0 {
                    Text("\(TokenPilotFormatters.compactNumber(tokens)) \(LedgerL10n.text("board.tok", language))")
                        .font(LedgerType.number(12, .medium))
                        .foregroundStyle(LedgerPalette.textMuted(scheme))
                } else {
                    Text(LedgerL10n.text("board.noValue", language))
                        .font(LedgerType.label(11))
                        .foregroundStyle(LedgerPalette.textFaint(scheme))
                }
            }

            if let worst = provider.worst {
                LedgerBar(
                    fraction: worst.fillFraction(percentDisplay),
                    elapsedFraction: worst.elapsedFraction(now: now),
                    color: LedgerPalette.risk(worst.risk, scheme)
                )
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let reset = worst.resetText(language: language, now: now) {
                        Text(reset)
                            .font(LedgerType.label(11))
                            .foregroundStyle(LedgerPalette.textMuted(scheme))
                    }
                    Spacer(minLength: 0)
                    if let short = worst.shortPace() {
                        LedgerChip(
                            text: LedgerL10n.text(short == .holds ? "pace.short.holds" : "pace.short.risk", language),
                            tone: short == .holds ? nil : LedgerPalette.warning(scheme)
                        )
                    }
                }
            } else if let message = provider.errorMessage {
                Text("\(LedgerL10n.text("board.failed", language)) · \(message)")
                    .font(LedgerType.label(11))
                    .foregroundStyle(LedgerPalette.textFaint(scheme))
                    .lineLimit(2)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    // MARK: Expanded detail

    @ViewBuilder
    private var detail: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let message = provider.errorBesideValue {
                Text("\(LedgerL10n.text("board.failed", language)) · \(message)")
                    .font(LedgerType.label(11))
                    .foregroundStyle(LedgerPalette.textMuted(scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
            let details = provider.details(binding: binding, now: now).filter { !$0.isEmpty }
            if !details.isEmpty {
                VStack(spacing: 8) {
                    ForEach(details) { detail in
                        LedgerWindowDetailRow(detail: detail, model: model, now: now)
                    }
                }
            }
            if !provider.valueWindows.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text(LedgerL10n.text("board.otherWindows", language))
                        .font(LedgerType.label(10, .semibold))
                        .foregroundStyle(LedgerPalette.textFaint(scheme))
                    ForEach(provider.valueWindows) { window in
                        HStack(spacing: 6) {
                            Text(window.label)
                                .font(LedgerType.label(11))
                                .foregroundStyle(LedgerPalette.textMuted(scheme))
                            Spacer(minLength: 0)
                            Text(window.valueText ?? "—")
                                .font(LedgerType.number(11, .medium))
                                .foregroundStyle(LedgerPalette.text(scheme))
                        }
                    }
                }
            }
            if let window = provider.worst, let spark = sparkline(for: window) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(window.label)
                        .font(LedgerType.label(10, .semibold))
                        .foregroundStyle(LedgerPalette.textFaint(scheme))
                    LedgerSparkline(samples: spark)
                        .frame(height: 26)
                }
            }
            HStack(spacing: 6) {
                if let worst = provider.worst {
                    LedgerChip(text: worst.source.label(language))
                    LedgerChip(
                        text: LedgerL10n.text(worst.freshness == .fresh ? "fresh.fresh" : (worst.freshness == .stale ? "fresh.stale" : "fresh.unavailable"), language),
                        tone: worst.freshness == .stale ? LedgerPalette.warning(scheme) : nil
                    )
                }
                Spacer(minLength: 0)
                if let snapshot = provider.snapshot, snapshot.todayTokens > 0 {
                    Text(LedgerL10n.format("board.todayTokens", language, TokenPilotFormatters.compactNumber(snapshot.todayTokens)))
                        .font(LedgerType.label(11))
                        .foregroundStyle(LedgerPalette.textMuted(scheme))
                }
            }
        }
        .padding(.horizontal, 14)
    }

    private func sparkline(for window: LedgerWindow) -> [ProviderLimitSample]? {
        guard let kind = limitKind(for: window) else { return nil }
        let samples = model.limitHistorySamples
            .filter { $0.provider == window.provider && $0.window == kind }
            .sorted { $0.timestamp < $1.timestamp }
        guard samples.count >= 3 else { return nil }
        return Array(samples.suffix(64))
    }

    private func limitKind(for window: LedgerWindow) -> LimitWindowKind? {
        switch window.label {
        case "5h": return .fiveHour
        case "7d": return .weekly
        case "30d": return .monthly
        case "24h": return .dailyRequests
        default: return nil
        }
    }
}

/// One window inside an expanded provider row. For the window the row above already shows, only the
/// lines that row leaves out.
struct LedgerWindowDetailRow: View {
    @Environment(\.colorScheme) private var scheme
    let detail: LedgerWindowDetail
    @ObservedObject var model: TokenPilotViewModel
    let now: Date

    private var language: TokenPilotLanguage { model.settings.localization.language }
    private var window: LedgerWindow { detail.window }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !detail.isRowWindow {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(window.label)
                        .font(LedgerType.label(11, .semibold))
                        .foregroundStyle(LedgerPalette.textMuted(scheme))
                    Spacer(minLength: 0)
                    Text("\(window.shownPercent(model.settings.capacityPercentDisplay) ?? 0)%")
                        .font(LedgerType.number(12, .semibold))
                        .foregroundStyle(LedgerPalette.risk(window.risk, scheme))
                    if let reset = window.resetText(language: language, now: now) {
                        Text("· \(reset)")
                            .font(LedgerType.label(11))
                            .foregroundStyle(LedgerPalette.textMuted(scheme))
                    }
                }
                LedgerBar(
                    fraction: window.fillFraction(model.settings.capacityPercentDisplay),
                    elapsedFraction: window.elapsedFraction(now: now),
                    color: LedgerPalette.risk(window.risk, scheme)
                )
            }
            if detail.showsPace, let sentence = window.paceSentence(language: language, now: now) {
                line(sentence)
            }
            if detail.showsUnusedHint, let resetAt = window.resetAt {
                let left = TokenPilotFormatters.compactRemainingTime(until: resetAt, now: now, language: language)
                line(LedgerL10n.format("board.unusedHint", language, left, window.remainingPercent ?? 0))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func line(_ text: String) -> some View {
        Text(text)
            .font(LedgerType.label(11))
            .foregroundStyle(LedgerPalette.textMuted(scheme))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Remaining-percent history for one window, drawn as a plain polyline.
struct LedgerSparkline: View {
    @Environment(\.colorScheme) private var scheme
    let samples: [ProviderLimitSample]

    var body: some View {
        GeometryReader { geo in
            let points = normalizedPoints(size: geo.size)
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(LedgerPalette.border(scheme).opacity(0.4))
                    .frame(height: 1)
                    .offset(y: geo.size.height / 2)
                Path { path in
                    guard let first = points.first else { return }
                    path.move(to: first)
                    for point in points.dropFirst() {
                        path.addLine(to: point)
                    }
                }
                .stroke(LedgerPalette.accent(scheme), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
        }
        .accessibilityHidden(true)
    }

    private func normalizedPoints(size: CGSize) -> [CGPoint] {
        guard samples.count > 1 else { return [] }
        let maxX = max(size.width - 2, 1)
        let maxY = max(size.height - 4, 1)
        return samples.enumerated().map { index, sample in
            let x = 1 + maxX * CGFloat(index) / CGFloat(samples.count - 1)
            let y = 2 + maxY * (1 - CGFloat(sample.remainingPercent) / 100.0)
            return CGPoint(x: x, y: y)
        }
    }
}
