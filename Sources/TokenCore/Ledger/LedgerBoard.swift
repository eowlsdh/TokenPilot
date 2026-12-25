import Foundation

// The board's view model: pure values derived from the data the app already collects.
// No SwiftUI here, so the binding-window logic can be reasoned about (and tested) on its own.

public enum LedgerSource: Equatable, Sendable {
    case providerReported
    case localActivity
    case experimental
    case bridge
    case manual
    case estimate
    case sample
    case unavailable

    public func label(_ language: TokenPilotLanguage) -> String {
        switch self {
        case .providerReported: return LedgerL10n.text("source.provider", language)
        case .localActivity: return LedgerL10n.text("source.local", language)
        case .experimental: return LedgerL10n.text("source.experimental", language)
        case .bridge: return LedgerL10n.text("source.bridge", language)
        case .manual: return LedgerL10n.text("source.manual", language)
        case .estimate: return LedgerL10n.text("source.estimate", language)
        case .sample: return LedgerL10n.text("source.sample", language)
        case .unavailable: return LedgerL10n.text("source.none", language)
        }
    }
}

public struct LedgerPaceInfo: Equatable, Sendable {
    public let estimatedExhaustionAt: Date
    public let hoursUntilExhaustion: Double
    public let hoursUntilReset: Double
    public let percentPerHour: Double

    public func exhaustsBeforeReset(resetAt: Date) -> Bool {
        estimatedExhaustionAt < resetAt
    }
}

public struct LedgerWindow: Identifiable, Equatable, Sendable {
    public let id: String
    public let provider: Provider
    public let providerWindowID: String
    public let label: String
    public let seriesUnit: CapacityUnit
    public let kind: CapacitySeriesKind
    public let usedPercent: Int?
    public let remainingPercent: Int?
    public let resetAt: Date?
    public let durationMinutes: Int?
    public let observedAt: Date
    public let risk: CapacityRisk
    public let freshness: CapacityFreshness
    public let eligibility: CapacityAlertEligibility
    public let source: LedgerSource
    public let pace: LedgerPaceInfo?
    public let valueText: String?

    /// A quota with a percentage. How full the context window is does not count: nothing resets it, and
    /// it blocks nobody.
    public var isPercentWindow: Bool { usedPercent != nil && seriesUnit == .percent && kind != .context }

    /// How far through the window's clock we are, 0...1. Nil when the window has no fixed length.
    public func elapsedFraction(now: Date) -> Double? {
        guard let resetAt, let durationMinutes, durationMinutes > 0 else { return nil }
        let total = Double(durationMinutes) * 60
        let remaining = resetAt.timeIntervalSince(now)
        guard remaining.isFinite, remaining <= total, remaining >= 0 else { return nil }
        return min(max(1 - remaining / total, 0), 1)
    }

    /// Where the clock's mark goes on the bar. A bar that shows what is left is compared with the time left,
    /// one that shows what is used with the time gone, so the fill and the mark can be read against each other.
    public func clockFraction(_ display: CapacityPercentDisplay, now: Date) -> Double? {
        elapsedFraction(now: now).map { display == .used ? $0 : 1 - $0 }
    }

    public func clockText(_ display: CapacityPercentDisplay, language: TokenPilotLanguage, now: Date) -> String? {
        clockFraction(display, now: now).map {
            LedgerL10n.format(display == .used ? "hero.elapsed" : "hero.timeLeft", language, Int(($0 * 100).rounded()))
        }
    }

    /// How many equal blocks the window's ruler has: hours for a short window, quarters for a day, days
    /// for a week or two. A month stays whole, since thirty slivers say nothing.
    public var rulerDivisions: Int {
        guard let durationMinutes, durationMinutes > 0 else { return 1 }
        if durationMinutes == 1_440 { return 4 }
        if durationMinutes < 1_440, durationMinutes % 60 == 0 { return durationMinutes / 60 }
        if durationMinutes % 1_440 == 0, durationMinutes <= 14 * 1_440 { return durationMinutes / 1_440 }
        return 1
    }

    /// A window about to reset with most of its allowance unused. Shown only in the expanded detail.
    public func unusedHint(now: Date) -> Bool {
        guard isPercentWindow, let remainingPercent, let resetAt, let durationMinutes else { return false }
        guard durationMinutes >= 24 * 60 else { return false }
        let hoursLeft = resetAt.timeIntervalSince(now) / 3600
        return hoursLeft > 0 && hoursLeft <= 12 && remainingPercent >= 60
    }
}

public struct LedgerProvider: Identifiable, Sendable {
    public let provider: Provider
    public let percentWindows: [LedgerWindow]
    public let valueWindows: [LedgerWindow]
    public let snapshot: ProviderSnapshot?
    public let errorMessage: String?

    public var id: Provider { provider }
    public var worst: LedgerWindow? { percentWindows.first }
    public var isStale: Bool { snapshot?.isStale ?? (!windows.isEmpty && windows.allSatisfy { $0.freshness == .stale }) }
    public var windows: [LedgerWindow] { percentWindows + valueWindows }

    /// There is something of this provider's to show: a limit, an amount, or recorded usage.
    var hasData: Bool {
        windows.contains { $0.remainingPercent != nil || $0.valueText != nil }
            || (snapshot.map { $0.todayTokens > 0 || !$0.events.isEmpty } ?? false)
    }

    /// The two tightest windows, which the closed row shows side by side. Shortest first rather than
    /// tightest first, so that the columns mean the same thing from one provider to the next.
    public var rowWindows: [LedgerWindow] {
        percentWindows.prefix(2).sorted { ($0.durationMinutes ?? .max) < ($1.durationMinutes ?? .max) }
    }

    /// The line under the provider's name.
    public func rowCaption(language: TokenPilotLanguage, now: Date) -> LedgerRowCaption {
        let stale = isStale ? LedgerL10n.text("fresh.stale", language) : nil
        guard let worst else {
            return LedgerRowCaption(warning: stale, text: errorMessage.map { "\(LedgerL10n.text("board.failed", language)) · \($0)" })
        }
        return LedgerRowCaption(
            warning: stale ?? (worst.shortPace() == .risk ? LedgerL10n.text("pace.short.risk", language) : nil),
            text: worst.resetText(language: language, now: now).map { "\(worst.label) · \($0)" }
        )
    }

    /// What VoiceOver reads for the closed row: the name, then what each column says in words.
    public func accessibilityLabel(name: String, display: CapacityPercentDisplay, language: TokenPilotLanguage, now: Date) -> String {
        let caption = rowCaption(language: language, now: now)
        var parts = [name, caption.warning]
        if let worst {
            for window in rowWindows {
                parts.append(window.spokenValue(display, language))
                parts.append(window.resetText(language: language, now: now, spoken: true))
            }
            parts.append(worst.source.label(language))
        } else {
            if let value = valueWindows.first, let text = value.valueText {
                parts.append("\(value.label) \(text)")
            } else if let tokens = snapshot?.todayTokens, tokens > 0 {
                parts.append(LedgerL10n.format("board.todayTokens", language, TokenPilotFormatters.compactNumber(tokens)))
            } else {
                parts.append(LedgerL10n.text("board.noValue", language))
            }
            parts.append(caption.text)
        }
        return parts.compactMap { $0 }.joined(separator: ", ")
    }

    /// What the opened row adds for each percentage window, tightest first. The hero already gives the
    /// projection for `binding`, so that window does not repeat it.
    public func details(binding: LedgerWindow?, now: Date) -> [LedgerWindowDetail] {
        let shown = Set(rowWindows.map(\.id))
        return percentWindows.enumerated().map { index, window in
            let hint = window.unusedHint(now: now)
            return LedgerWindowDetail(
                window: window,
                isRowWindow: shown.contains(window.id),
                showsReset: index > 0 && window.resetAt != nil && !hint,
                showsPace: window.shortPace() != nil && window.id != binding?.id,
                showsUnusedHint: hint
            )
        }
    }

    /// Amounts the closed row leaves out. With no percentage to show, it already gives the first one.
    public var detailValues: [LedgerWindow] { worst == nil ? Array(valueWindows.dropFirst()) : valueWindows }

    /// The last refresh failed but an earlier value is still shown. Without a value the closed row
    /// already carries the error.
    public var errorBesideValue: String? { worst == nil ? nil : errorMessage }
}

public struct LedgerRowCaption: Equatable, Sendable {
    public let warning: String?
    public let text: String?
}

/// One percentage window in an opened provider row.
public struct LedgerWindowDetail: Identifiable, Equatable, Sendable {
    public let window: LedgerWindow
    /// The closed row above already shows this window's number and bar.
    public let isRowWindow: Bool
    /// The closed row gives the reset of the tightest window only.
    public let showsReset: Bool
    public let showsPace: Bool
    public let showsUnusedHint: Bool

    public var id: String { window.id }
    public var isEmpty: Bool { isRowWindow && !showsReset && !showsPace && !showsUnusedHint }
}

public struct LedgerBoard: Sendable {
    public let providers: [LedgerProvider]
    public let binding: LedgerWindow?
    public let now: Date

    /// Nothing is connected yet. A failed provider is not a first run: its error has to stay visible.
    public var needsSetup: Bool {
        providers.allSatisfy { !$0.hasData && $0.errorMessage == nil }
    }

    // MARK: Build

    public static func build(
        snapshots: [ProviderSnapshot],
        assessments: [CapacityAssessment],
        presentations: [CapacityPresentation],
        errors: [CapacityRefreshError],
        enabledProviders: [Provider],
        percentDisplay: CapacityPercentDisplay,
        language: TokenPilotLanguage,
        now: Date
    ) -> LedgerBoard {
        let presentationByIndex: [CapacityPresentation?] = {
            guard presentations.count == assessments.count else {
                return Array(repeating: nil, count: assessments.count)
            }
            return presentations.map(Optional.some)
        }()

        var windowsByProvider: [Provider: [LedgerWindow]] = [:]
        for (index, assessment) in assessments.enumerated() {
            let presentation = presentationByIndex[index]
            let window = makeWindow(assessment: assessment, presentation: presentation, percentDisplay: percentDisplay, language: language, now: now)
            windowsByProvider[assessment.observation.seriesID.provider, default: []].append(window)
        }

        for sample in snapshots where sample.dataSource == .mock && windowsByProvider[sample.provider] == nil {
            windowsByProvider[sample.provider] = sampleWindows(sample, language: language)
        }
        for snapshot in snapshots where snapshot.dataSource != .mock && windowsByProvider[snapshot.provider] == nil {
            windowsByProvider[snapshot.provider] = snapshotWindows(snapshot, percentDisplay: percentDisplay, language: language)
        }

        let snapshotByProvider = Dictionary(snapshots.map { ($0.provider, $0) }, uniquingKeysWith: { first, _ in first })
        let errorByProvider = Dictionary(grouping: errors.filter { $0.category != .disabled }, by: \.provider).compactMapValues { $0.first?.localizedMessage(language) }

        var providers: [LedgerProvider] = []

        let ordered: [Provider] = enabledProviders.isEmpty ? Provider.allCases : enabledProviders
        for provider in ordered {
            let windows = windowsByProvider[provider] ?? []
            let percent = windows.filter(\.isPercentWindow).sorted(by: isMoreBinding)
            let others = windows.filter { !$0.isPercentWindow }
            let values = others.filter { $0.kind != .context } + others.filter { $0.kind == .context }
            let snapshot = snapshotByProvider[provider]
            let hasAnything = snapshot != nil || !windows.isEmpty || errorByProvider[provider] != nil
            guard hasAnything else { continue }
            providers.append(
                LedgerProvider(
                    provider: provider,
                    percentWindows: percent,
                    valueWindows: values,
                    snapshot: snapshot,
                    errorMessage: errorByProvider[provider]
                )
            )
        }

        // Provider order follows the same urgency rule as the hero: whoever is closest to a wall first.
        providers.sort { lhs, rhs in
            if let l = lhs.worst, let r = rhs.worst {
                if isMoreBinding(l, r) { return true }
                if isMoreBinding(r, l) { return false }
                return lhs.provider.rawValue < rhs.provider.rawValue
            }
            if lhs.worst != nil { return true }
            if rhs.worst != nil { return false }
            return lhs.provider.rawValue < rhs.provider.rawValue
        }

        let candidates = providers.compactMap(\.worst).filter { window in
            window.freshness != .unavailable && window.remainingPercent != nil
        }
        let fresh = candidates.filter { $0.freshness == .fresh }
        let binding = (fresh.isEmpty ? candidates : fresh).sorted(by: isMoreBinding).first

        return LedgerBoard(providers: providers, binding: binding, now: now)
    }

    // MARK: Window derivation

    private static func makeWindow(
        assessment: CapacityAssessment,
        presentation: CapacityPresentation?,
        percentDisplay: CapacityPercentDisplay,
        language: TokenPilotLanguage,
        now: Date
    ) -> LedgerWindow {
        let observation = assessment.observation
        let series = observation.seriesID
        let data = presentation?.data ?? [:]
        let used = observation.value.usedPercent ?? Int(data["usedPercent"] ?? "")
        let remaining = used.map { min(max(100 - $0, 0), 100) }

        var pace: LedgerPaceInfo?
        if assessment.freshness == .fresh,
           let projection = CapacityPaceService().projection(observation: observation, now: now) {
            pace = LedgerPaceInfo(
                estimatedExhaustionAt: projection.estimatedExhaustionAt,
                hoursUntilExhaustion: projection.hoursUntilExhaustion,
                hoursUntilReset: max(observation.resetAt?.timeIntervalSince(now) ?? 0, 0) / 3600,
                percentPerHour: projection.percentPerHour
            )
        }

        return LedgerWindow(
            id: assessment.transitionKey,
            provider: series.provider,
            providerWindowID: series.providerWindowID,
            label: windowLabel(series, language),
            seriesUnit: series.unit,
            kind: series.kind,
            usedPercent: used,
            remainingPercent: remaining,
            resetAt: observation.resetAt,
            durationMinutes: series.nominalDurationMinutes,
            observedAt: observation.observedAt,
            risk: assessment.risk,
            freshness: assessment.freshness,
            eligibility: assessment.alertEligibility,
            source: source(assessment: assessment),
            pace: pace,
            valueText: series.kind == .context && series.unit == .percent
                ? remaining.map { "\(percentDisplay.shown(remaining: $0, used: used))%" }
                : valueText(presentation: presentation, series: series, language: language)
        )
    }

    /// Sample data has no evidence behind it, so that it cannot reach the history or the alerts. These
    /// windows exist only on the board.
    private static func sampleWindows(_ snapshot: ProviderSnapshot, language: TokenPilotLanguage) -> [LedgerWindow] {
        func window(_ id: String, minutes: Int, unit: CapacityUnit, used: Int?, resetAt: Date?, valueText: String?) -> LedgerWindow {
            LedgerWindow(
                id: "sample-\(snapshot.provider.rawValue)-\(id)",
                provider: snapshot.provider,
                providerWindowID: id,
                label: windowName(id, language),
                seriesUnit: unit,
                kind: .fixedReset,
                usedPercent: used,
                remainingPercent: used.map { 100 - $0 },
                resetAt: resetAt,
                durationMinutes: minutes,
                observedAt: snapshot.updatedAt,
                risk: .normal,
                freshness: .fresh,
                eligibility: .ineligible,
                source: .sample,
                pace: nil,
                valueText: valueText
            )
        }
        return [
            snapshot.fiveHour.map { window("five-hour", minutes: 300, unit: .percent, used: $0.usedPercent, resetAt: $0.resetAt, valueText: nil) },
            snapshot.weekly.map { window("seven-day", minutes: 10_080, unit: .percent, used: $0.usedPercent, resetAt: $0.resetAt, valueText: nil) },
            snapshot.dailyRequestsUsed.map {
                window("daily-requests", minutes: 1_440, unit: .requestCount, used: nil, resetAt: nil, valueText: countText(String($0), "count.requests", language))
            }
        ].compactMap { $0 }
    }

    /// The two values that never come with evidence: how full Grok's context is, and the last DeepSeek
    /// balance after a failed request. Neither is a limit, but "no value" beside them is wrong. Any other
    /// reading without evidence was withheld on purpose and stays off the board.
    private static func snapshotWindows(_ snapshot: ProviderSnapshot, percentDisplay: CapacityPercentDisplay, language: TokenPilotLanguage) -> [LedgerWindow] {
        func window(_ id: String, kind: CapacitySeriesKind, unit: CapacityUnit, used: Int?, source: LedgerSource, valueText: String) -> LedgerWindow {
            LedgerWindow(
                id: "snapshot-\(snapshot.provider.rawValue)-\(id)",
                provider: snapshot.provider,
                providerWindowID: id,
                label: windowName(id, language),
                seriesUnit: unit,
                kind: kind,
                usedPercent: used,
                remainingPercent: used.map { min(max(100 - $0, 0), 100) },
                resetAt: nil,
                durationMinutes: nil,
                observedAt: snapshot.updatedAt,
                risk: snapshot.isStale ? .stale : .informational,
                freshness: snapshot.isStale ? .stale : .fresh,
                eligibility: .ineligible,
                source: source,
                pace: nil,
                valueText: valueText
            )
        }
        let balance = snapshot.provider == .deepseek && snapshot.isStale ? snapshot.balance : nil
        let context = snapshot.provider == .xai ? snapshot.contextWindowUsedPercent : nil
        return [
            balance.map {
                window("balance", kind: .balance, unit: .currency, used: nil, source: .providerReported,
                       valueText: moneyText("\($0.toppedUpBalance)", currency: $0.currency))
            },
            context.map {
                window("context", kind: .context, unit: .percent, used: $0, source: .localActivity,
                       valueText: "\(percentDisplay.shown(remaining: min(max(100 - $0, 0), 100), used: $0))%")
            }
        ].compactMap { $0 }
    }

    static func source(assessment: CapacityAssessment) -> LedgerSource {
        // Growing old does not change who said it. A stale assessment only says "stale", so ask again
        // as of the moment the reading was taken.
        let observation = assessment.observation
        let reason = assessment.eligibilityReason == .staleEvidence
            ? CapacityAssessmentService().assess(observation, now: observation.observedAt).eligibilityReason
            : assessment.eligibilityReason
        switch reason {
        case .eligible:
            return .providerReported
        case .manualSource, .pendingBalanceBinding:
            return .manual
        case .activityOnly:
            return .localActivity
        case .unsupportedSource:
            switch observation.stability {
            case .compatibilityBridge: return .bridge
            case .experimentalTransport: return .experimental
            case .supported: return .localActivity
            case .manual: return .manual
            case .unavailable: return .unavailable
            }
        case .invalidEvidence, .staleEvidence:
            return .unavailable
        }
    }

    private static func windowLabel(_ series: CapacitySeriesID, _ language: TokenPilotLanguage) -> String {
        if let minutes = series.durationMinutes {
            if minutes == 300 { return "5h" }
            if minutes == 10_080 { return "7d" }
            if minutes == 43_200 || minutes == 44_640 { return "30d" }
            if minutes == 1_440 { return "24h" }
            if minutes % 1_440 == 0 { return "\(minutes / 1_440)d" }
            if minutes % 60 == 0 { return "\(minutes / 60)h" }
            return "\(minutes)m"
        }
        return windowName(series.providerWindowID, language)
    }

    static func windowName(_ providerWindowID: String, _ language: TokenPilotLanguage) -> String {
        switch providerWindowID {
        case "five-hour": return "5h"
        case "seven-day": return "7d"
        case "daily-requests": return "24h"
        case "balance": return LedgerL10n.text("window.balance", language)
        case "session-cost": return LedgerL10n.text("window.session", language)
        case "rate-limit", "zai-tokens-limit", "usage-limits": return LedgerL10n.text("window.limit", language)
        case "credits-used", "openrouter-credits": return LedgerL10n.text("window.credits", language)
        case "context", "context-percent": return LedgerL10n.text("window.context", language)
        case "jetbrains-quota": return LedgerL10n.text("window.quota", language)
        case "minimax-token-plan": return LedgerL10n.text("window.plan", language)
        case "opencode-go-rolling": return "5h"
        case "opencode-go-monthly": return "30d"
        default: return providerWindowID
        }
    }

    static func countText(_ count: String, _ key: String, _ language: TokenPilotLanguage) -> String {
        LedgerL10n.format(key, language, Int(count).map(TokenPilotFormatters.compactNumber) ?? count)
    }

    private static func moneyText(_ amount: String, currency: String) -> String {
        guard currency.uppercased() == "USD" else { return "\(currency.uppercased()) \(amount)" }
        return TokenPilotFormatters.cost(Decimal(string: amount) ?? 0)
    }

    private static func valueText(presentation: CapacityPresentation?, series: CapacitySeriesID, language: TokenPilotLanguage) -> String? {
        guard let data = presentation?.data else { return nil }
        switch series.unit {
        case .currency:
            guard let amount = data["amount"], let currency = data["currency"] else { return nil }
            return moneyText(amount, currency: currency)
        case .requestCount:
            return data["count"].map { countText($0, "count.requests", language) }
        case .tokens:
            return data["tokens"].map { countText($0, "count.tokens", language) }
        case .credits:
            return data["credits"]
        case .percent:
            return nil
        }
    }

    // MARK: Ordering — "what will stop me first"

    /// True when `lhs` is the more pressing limit than `rhs`.
    ///
    /// Tiers: already exhausted, projected to run out before its reset, everything else fresh,
    /// then stale/unavailable readings. Inside a tier the closer-to-empty window wins, except in
    /// the projected-exhaustion tier where the shorter time-to-empty relative to the reset wins.
    static func isMoreBinding(_ lhs: LedgerWindow, _ rhs: LedgerWindow) -> Bool {
        let lt = tier(lhs)
        let rt = tier(rhs)
        if lt != rt { return lt < rt }
        switch lt {
        case 1:
            let lr = ratio(lhs)
            let rr = ratio(rhs)
            if lr != rr { return lr < rr }
        default:
            break
        }
        let lRemaining = lhs.remainingPercent ?? 999
        let rRemaining = rhs.remainingPercent ?? 999
        if lRemaining != rRemaining { return lRemaining < rRemaining }
        let lReset = lhs.resetAt ?? .distantFuture
        let rReset = rhs.resetAt ?? .distantFuture
        if lReset != rReset { return lReset < rReset }
        return lhs.id < rhs.id
    }

    private static func tier(_ window: LedgerWindow) -> Int {
        if window.freshness == .stale || window.freshness == .unavailable { return 3 }
        if window.remainingPercent == 0 { return 0 }
        if let resetAt = window.resetAt, let pace = window.pace, pace.exhaustsBeforeReset(resetAt: resetAt) {
            return 1
        }
        return 2
    }

    private static func ratio(_ window: LedgerWindow) -> Double {
        guard let pace = window.pace else { return .infinity }
        // Rounded rather than compared within a tolerance, which would not be transitive.
        return (pace.hoursUntilExhaustion / max(pace.hoursUntilReset, 0.01) * 10_000).rounded()
    }
}

// MARK: - Formatted presentation helpers

extension LedgerWindowDetail {
    /// What the opened row says about this window in words. Each line names the window it is about.
    public func lines(language: TokenPilotLanguage, now: Date) -> [String] {
        let reset = isRowWindow && showsReset ? window.resetText(language: language, now: now) : nil
        let pace = showsPace ? window.paceSentence(language: language, now: now) : nil
        var lines: [String] = []
        let status = [reset, pace].compactMap { $0 }
        if !status.isEmpty { lines.append(([window.label] + status).joined(separator: " · ")) }
        if showsUnusedHint, let resetAt = window.resetAt {
            let left = TokenPilotFormatters.compactRemainingTime(until: resetAt, now: now, language: language)
            lines.append("\(window.label) · \(LedgerL10n.format("board.unusedHint", language, left, window.remainingPercent ?? 0))")
        }
        return lines
    }
}

extension LedgerWindow {
    /// The number the user chose to read (remaining or used).
    public func shownPercent(_ display: CapacityPercentDisplay) -> Int? {
        guard let remainingPercent else { return nil }
        return display.shown(remaining: remainingPercent, used: usedPercent)
    }

    public func fillFraction(_ display: CapacityPercentDisplay) -> Double {
        Double(shownPercent(display) ?? 0) / 100.0
    }

    /// One sentence under the bar. Every projection carries the word "estimated" through the
    /// "(est.)" suffix, so a burn-rate guess is never read as provider-reported quota.
    public func paceSentence(language: TokenPilotLanguage, now: Date, spoken: Bool = false) -> String? {
        if let remainingPercent, remainingPercent == 0 {
            if let resetAt {
                let left = Self.timeLeft(until: resetAt, now: now, language: language, spoken: spoken)
                return LedgerL10n.format("pace.exhausted", language, left)
            }
            return LedgerL10n.text("pace.exhaustedNoReset", language)
        }
        guard let pace else { return nil }
        if let resetAt = resetAt, pace.exhaustsBeforeReset(resetAt: resetAt) {
            let eta = Self.timeLeft(until: pace.estimatedExhaustionAt, now: now, language: language, spoken: spoken)
            return LedgerL10n.format("pace.runsOut", language, eta)
        }
        return LedgerL10n.text("pace.holds", language)
    }

    /// Two-or-three syllable verdict for the collapsed row; the full sentence lives in the detail.
    /// Either the window lasts until its reset or it does not; anything between would be a warning
    /// the projection does not support.
    public enum ShortPace: Equatable, Sendable {
        case holds
        case risk
    }

    public func shortPace() -> ShortPace? {
        if remainingPercent == 0 { return .risk }
        guard let pace else { return nil }
        if let resetAt, pace.exhaustsBeforeReset(resetAt: resetAt) { return .risk }
        return .holds
    }

    public func resetText(language: TokenPilotLanguage, now: Date, spoken: Bool = false) -> String? {
        guard let resetAt else { return nil }
        guard resetAt > now else { return LedgerL10n.text("reset.anyMoment", language) }
        return LedgerL10n.format("reset.in", language, Self.timeLeft(until: resetAt, now: now, language: language, spoken: spoken))
    }

    // MARK: VoiceOver

    /// Everything the hero shows, as one sentence that starts with what it is about.
    public func accessibilityLabel(name: String, display: CapacityPercentDisplay, language: TokenPilotLanguage, now: Date) -> String {
        [
            LedgerL10n.text("board.constrained", language),
            "\(name) \(spokenValue(display, language))",
            freshness == .stale ? LedgerL10n.text("fresh.stale", language) : nil,
            resetText(language: language, now: now, spoken: true),
            source.label(language),
            paceSentence(language: language, now: now, spoken: true),
            clockText(display, language: language, now: now)
        ].compactMap { $0 }.joined(separator: ", ")
    }

    /// "5 hours 42% left".
    func spokenValue(_ display: CapacityPercentDisplay, _ language: TokenPilotLanguage) -> String {
        let unit = LedgerL10n.text(display == .used ? "board.used" : "board.remaining", language)
        return "\(Self.spelledOut(label, language)) \(shownPercent(display) ?? 0)% \(unit)"
    }

    private static func timeLeft(until date: Date, now: Date, language: TokenPilotLanguage, spoken: Bool) -> String {
        let compact = TokenPilotFormatters.compactRemainingTime(until: date, now: now, language: language)
        return spoken ? spelledOut(compact, language) : compact
    }

    /// "5h", "7d" and "24m" are read out as letters. Anything else is already words.
    private static func spelledOut(_ compact: String, _ language: TokenPilotLanguage) -> String {
        let units: [Character: (unit: NSCalendar.Unit, seconds: TimeInterval)] = ["d": (.day, 86_400), "h": (.hour, 3_600), "m": (.minute, 60)]
        guard let last = compact.last, let unit = units[last], let count = Int(compact.dropLast()) else { return compact }
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = LocalizedDateLabels.locale(for: LedgerL10n.effective(language))
        let formatter = DateComponentsFormatter()
        formatter.calendar = calendar
        formatter.unitsStyle = .full
        formatter.allowedUnits = unit.unit
        return formatter.string(from: TimeInterval(count) * unit.seconds) ?? compact
    }
}

extension LedgerBoard {
    /// Today's totals across all enabled providers, from the already-aggregated usage snapshot.
    public static func todayMetrics(from usage: AggregatedUsage) -> (tokens: Int, cost: Decimal, cachePercent: Int?) {
        let metrics = usage.metrics
        let cachePercent: Int? = metrics.totalTokens > 0
            ? Int((Double(metrics.cacheTokens) / Double(metrics.totalTokens) * 100).rounded())
            : nil
        return (metrics.totalTokens, metrics.estimatedCostUSD, cachePercent)
    }
}
