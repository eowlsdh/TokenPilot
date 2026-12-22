import Foundation
import TokenCore

// The board's view model: pure values derived from the data the app already collects.
// No SwiftUI here, so the binding-window logic can be reasoned about (and tested) on its own.

enum LedgerSource: Equatable {
    case providerReported
    case localActivity
    case experimental
    case bridge
    case manual
    case estimate
    case unavailable

    func label(_ language: TokenPilotLanguage) -> String {
        switch self {
        case .providerReported: return LedgerL10n.text("source.provider", language)
        case .localActivity: return LedgerL10n.text("source.local", language)
        case .experimental: return LedgerL10n.text("source.experimental", language)
        case .bridge: return LedgerL10n.text("source.bridge", language)
        case .manual: return LedgerL10n.text("source.manual", language)
        case .estimate: return LedgerL10n.text("source.estimate", language)
        case .unavailable: return LedgerL10n.text("source.none", language)
        }
    }
}

struct LedgerPaceInfo: Equatable {
    let zone: CapacityPacingZone
    let estimatedExhaustionAt: Date
    let hoursUntilExhaustion: Double
    let hoursUntilReset: Double
    let percentPerHour: Double

    func exhaustsBeforeReset(resetAt: Date) -> Bool {
        estimatedExhaustionAt < resetAt
    }
}

struct LedgerWindow: Identifiable, Equatable {
    let id: String
    let provider: Provider
    let providerWindowID: String
    let label: String
    let seriesUnit: CapacityUnit
    let usedPercent: Int?
    let remainingPercent: Int?
    let resetAt: Date?
    let durationMinutes: Int?
    let observedAt: Date
    let risk: CapacityRisk
    let freshness: CapacityFreshness
    let eligibility: CapacityAlertEligibility
    let source: LedgerSource
    let pace: LedgerPaceInfo?
    let valueText: String?

    var isPercentWindow: Bool { usedPercent != nil && seriesUnit == .percent }

    /// How far through the window's clock we are, 0...1. Nil when the window has no fixed length.
    func elapsedFraction(now: Date) -> Double? {
        guard let resetAt, let durationMinutes, durationMinutes > 0 else { return nil }
        let total = Double(durationMinutes) * 60
        let remaining = resetAt.timeIntervalSince(now)
        guard remaining.isFinite, remaining <= total, remaining >= 0 else { return nil }
        return min(max(1 - remaining / total, 0), 1)
    }

    /// A window about to reset with most of its allowance unused. Shown only in the expanded detail.
    func unusedHint(now: Date) -> Bool {
        guard isPercentWindow, let remainingPercent, let resetAt, let durationMinutes else { return false }
        guard durationMinutes >= 24 * 60 else { return false }
        let hoursLeft = resetAt.timeIntervalSince(now) / 3600
        return hoursLeft > 0 && hoursLeft <= 12 && remainingPercent >= 60
    }
}

struct LedgerProvider: Identifiable {
    let provider: Provider
    let percentWindows: [LedgerWindow]
    let valueWindows: [LedgerWindow]
    let snapshot: ProviderSnapshot?
    let errorMessage: String?

    var id: Provider { provider }
    var worst: LedgerWindow? { percentWindows.first }
    var isStale: Bool { snapshot?.isStale ?? percentWindows.allSatisfy { $0.freshness == .stale } }
    var windows: [LedgerWindow] { percentWindows + valueWindows }
}

struct LedgerBoard {
    let providers: [LedgerProvider]
    let binding: LedgerWindow?
    let now: Date

    var isEmpty: Bool { providers.isEmpty }

    // MARK: Build

    static func build(
        snapshots: [ProviderSnapshot],
        assessments: [CapacityAssessment],
        presentations: [CapacityPresentation],
        errors: [CapacityRefreshError],
        enabledProviders: [Provider],
        percentDisplay: CapacityPercentDisplay,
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
            let window = makeWindow(assessment: assessment, presentation: presentation, now: now)
            windowsByProvider[assessment.observation.seriesID.provider, default: []].append(window)
        }

        let snapshotByProvider = Dictionary(uniqueKeysWithValues: snapshots.map { ($0.provider, $0) })
        let errorByProvider = Dictionary(grouping: errors, by: \.provider).compactMapValues { $0.first?.redactedMessage }

        var providers: [LedgerProvider] = []

        let ordered: [Provider] = enabledProviders.isEmpty ? Provider.allCases : enabledProviders
        for provider in ordered {
            let windows = windowsByProvider[provider] ?? []
            let percent = windows.filter(\.isPercentWindow).sorted(by: isMoreBinding)
            let values = windows.filter { !$0.isPercentWindow }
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
        now: Date
    ) -> LedgerWindow {
        let observation = assessment.observation
        let series = observation.seriesID
        let data = presentation?.data ?? [:]
        let used = observation.value.usedPercent ?? Int(data["usedPercent"] ?? "")
        let remaining = used.map { min(max(100 - $0, 0), 100) }

        let paceService = CapacityPaceService()
        var pace: LedgerPaceInfo?
        if let projection = paceService.projection(observation: observation, now: now) {
            let zone = paceService.pacingZone(observation: observation, now: now)?.zone ?? .safe
            pace = LedgerPaceInfo(
                zone: zone,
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
            label: windowLabel(series),
            seriesUnit: series.unit,
            usedPercent: used,
            remainingPercent: remaining,
            resetAt: observation.resetAt,
            durationMinutes: series.durationMinutes,
            observedAt: observation.observedAt,
            risk: assessment.risk,
            freshness: assessment.freshness,
            eligibility: assessment.alertEligibility,
            source: source(assessment: assessment),
            pace: pace,
            valueText: valueText(presentation: presentation, series: series)
        )
    }

    static func source(assessment: CapacityAssessment) -> LedgerSource {
        switch assessment.eligibilityReason {
        case .eligible:
            return .providerReported
        case .manualSource, .pendingBalanceBinding:
            return .manual
        case .activityOnly:
            return .localActivity
        case .staleEvidence:
            return .providerReported
        case .unsupportedSource:
            switch assessment.observation.stability {
            case .compatibilityBridge: return .bridge
            case .experimentalTransport: return .experimental
            case .supported: return .localActivity
            case .manual: return .manual
            case .unavailable: return .unavailable
            }
        case .invalidEvidence:
            return .unavailable
        }
    }

    static func windowLabel(_ series: CapacitySeriesID) -> String {
        if let minutes = series.durationMinutes {
            if minutes == 300 { return "5h" }
            if minutes == 10_080 { return "7d" }
            if minutes == 43_200 || minutes == 44_640 { return "30d" }
            if minutes == 1_440 { return "24h" }
            if minutes % 1_440 == 0 { return "\(minutes / 1_440)d" }
            if minutes % 60 == 0 { return "\(minutes / 60)h" }
            return "\(minutes)m"
        }
        switch series.providerWindowID {
        case "five-hour": return "5h"
        case "seven-day": return "7d"
        case "daily-requests": return "24h"
        case "balance": return "Balance"
        case "session-cost": return "Session"
        case "rate-limit", "zai-tokens-limit", "usage-limits": return "Limit"
        case "credits-used", "openrouter-credits": return "Credits"
        case "context", "context-percent": return "Context"
        case "jetbrains-quota": return "Quota"
        case "minimax-token-plan": return "Plan"
        case "opencode-go-rolling": return "5h"
        case "opencode-go-monthly": return "30d"
        default: return series.providerWindowID
        }
    }

    private static func valueText(presentation: CapacityPresentation?, series: CapacitySeriesID) -> String? {
        guard let data = presentation?.data else { return nil }
        switch series.unit {
        case .currency:
            guard let amount = data["amount"], let currency = data["currency"] else { return nil }
            let value = Decimal(string: amount) ?? 0
            if currency.uppercased() == "USD" {
                return TokenPilotFormatters.cost(value)
            }
            return "\(currency.uppercased()) \(amount)"
        case .requestCount:
            guard let count = data["count"] else { return nil }
            return count
        case .tokens:
            guard let tokens = data["tokens"] else { return nil }
            return tokens
        case .credits:
            guard let credits = data["credits"] else { return nil }
            return credits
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
            if abs(lr - rr) > 0.0001 { return lr < rr }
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
        return pace.hoursUntilExhaustion / max(pace.hoursUntilReset, 0.01)
    }
}

// MARK: - Formatted presentation helpers

extension LedgerWindow {
    /// The number the user chose to read (remaining or used).
    func shownPercent(_ display: CapacityPercentDisplay) -> Int? {
        guard let remainingPercent else { return nil }
        return display.shown(remaining: remainingPercent, used: usedPercent)
    }

    func fillFraction(_ display: CapacityPercentDisplay) -> Double {
        Double(shownPercent(display) ?? 0) / 100.0
    }

    /// One sentence under the bar. Every projection carries the word "estimated" through the
    /// "(est.)" suffix, so a burn-rate guess is never read as provider-reported quota.
    func paceSentence(language: TokenPilotLanguage, now: Date) -> String? {
        if let remainingPercent, remainingPercent == 0 {
            if let resetAt {
                let left = TokenPilotFormatters.compactRemainingTime(until: resetAt, now: now, language: language)
                return LedgerL10n.format("pace.exhausted", language, left)
            }
            return LedgerL10n.text("pace.exhaustedNoReset", language)
        }
        guard let pace else { return nil }
        if let resetAt = resetAt, pace.exhaustsBeforeReset(resetAt: resetAt) {
            let eta = TokenPilotFormatters.compactRemainingTime(until: pace.estimatedExhaustionAt, now: now, language: language)
            return LedgerL10n.format("pace.runsOut", language, eta)
        }
        if pace.zone == .steady || pace.zone == .hot {
            return LedgerL10n.text("pace.tight", language)
        }
        return LedgerL10n.text("pace.holds", language)
    }

    /// Two-or-three syllable verdict for the collapsed row; the full sentence lives in the detail.
    enum ShortPace: Equatable {
        case holds
        case tight
        case risk
    }

    func shortPace() -> ShortPace? {
        if remainingPercent == 0 { return .risk }
        guard let pace else { return nil }
        if let resetAt, pace.exhaustsBeforeReset(resetAt: resetAt) { return .risk }
        if pace.zone == .steady || pace.zone == .hot { return .tight }
        return .holds
    }

    func resetText(language: TokenPilotLanguage, now: Date) -> String? {
        guard let resetAt else { return nil }
        guard resetAt > now else { return LedgerL10n.text("reset.anyMoment", language) }
        return LedgerL10n.format("reset.in", language, TokenPilotFormatters.compactRemainingTime(until: resetAt, now: now, language: language))
    }
}

extension LedgerBoard {
    /// Today's totals across all enabled providers, from the already-aggregated usage snapshot.
    static func todayMetrics(from usage: AggregatedUsage) -> (tokens: Int, cost: Decimal, cachePercent: Int?) {
        let metrics = usage.metrics
        let cachePercent: Int? = metrics.totalTokens > 0
            ? Int((Double(metrics.cacheTokens) / Double(metrics.totalTokens) * 100).rounded())
            : nil
        return (metrics.totalTokens, metrics.estimatedCostUSD, cachePercent)
    }
}
