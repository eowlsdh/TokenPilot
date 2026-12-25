import Foundation

public enum Provider: String, Codable, CaseIterable, Identifiable, Sendable {
    case claude
    case codex
    case gemini
    case deepseek
    case xai
    case opencode
    case kiro
    case jetbrains
    case minimax
    case zai
    case openrouter
    case commandcode

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .claude: return "Claude Code"
        case .codex: return "Codex"
        case .gemini: return "Antigravity CLI"
        case .deepseek: return "DeepSeek"
        case .xai: return "Grok / xAI API"
        case .opencode: return "opencode"
        case .kiro: return "Kiro"
        case .jetbrains: return "JetBrains AI Assistant"
        case .minimax: return "MiniMax"
        case .zai: return "Z.ai"
        case .openrouter: return "OpenRouter"
        case .commandcode: return "Command Code"
        }
    }

    public var shortName: String {
        switch self {
        case .claude: return "Cl"
        case .codex: return "Co"
        case .gemini: return "AG"
        case .deepseek: return "DS"
        case .xai: return "xAI"
        case .opencode: return "OC"
        case .kiro: return "Ki"
        case .jetbrains: return "JB"
        case .minimax: return "MM"
        case .zai: return "ZA"
        case .openrouter: return "OR"
        case .commandcode: return "CC"
        }
    }

    public var iconName: String {
        switch self {
        case .claude: return "brain"
        case .codex: return "terminal"
        case .gemini: return "sparkles"
        case .deepseek: return "dollarsign.circle"
        case .xai: return "server.rack"
        case .opencode: return "chevron.left.forwardslash.chevron.right"
        case .kiro: return "cube.transparent"
        case .jetbrains: return "cursorarrow.click"
        case .minimax: return "waveform.path.ecg"
        case .zai: return "globe"
        case .openrouter: return "arrow.triangle.branch"
        case .commandcode: return "terminal.fill"
        }
    }
}

public enum MenuBarDisplayStyle: String, Codable, CaseIterable, Sendable {
    case detailed = "Detailed"
    case compact = "Compact"
    case iconOnly = "Icon Only"
    case providerMetrics = "Provider Metrics"
}
public enum MenuBarProviderGrouping: String, Codable, CaseIterable, Sendable {
    case combined = "Combined"
    case separate = "Separate"
}

/// What the provider-metrics menu bar block draws under its percentage.
///
/// Benchmarked against the icon styles in Claude Usage Tracker (battery,
/// progress bar, percentage only) and ClaudeBar's color-coded quota bars: a
/// trend line answers "which way is it going", a bar answers "how much is left"
/// at a glance, and some users want neither.
public enum MenuBarTrendStyle: String, Codable, CaseIterable, Sendable {
    /// Remaining-percent trend line from stored limit samples (the original behavior).
    case sparkline = "Sparkline"
    /// Filled bar showing the remaining percent currently displayed.
    case bar = "Bar"
    /// Percentage text only.
    case off = "Off"
}

/// How much horizontal menu bar room TokenPilot may take for its text layouts.
///
/// Menu bar width is scarce — more so on a notched display, where every point
/// TokenPilot takes is a point another app's item loses. The detailed title can
/// reach 27 monospaced cells once two windows each carry a reset countdown
/// (`5h 100%·4h58m · 7d 85%·4d7h`), which is roughly an eighth of a laptop menu
/// bar for one utility.
///
/// The budget trims whole components — never mid-word, never an ellipsis — so
/// whatever survives is still readable and still true.
public enum MenuBarWidthLimit: String, Codable, CaseIterable, Sendable {
    /// No cap: whatever the layout produces.
    case full = "Full"
    /// Room for both readings once the decoration around them is dropped.
    case standard = "Standard"
    /// Room for one reading.
    case narrow = "Narrow"

    /// Budget in monospaced character cells; `nil` means uncapped.
    ///
    /// 26 is what two undecorated readings cost in the widest real case
    /// (`15m 40% EXP · 4h 75% EXP`), so the standard budget trims decoration
    /// without ever hiding a reading. 13 is what one costs, which is the point
    /// of the narrow one.
    public var characterBudget: Int? {
        switch self {
        case .full: return nil
        case .standard: return 26
        case .narrow: return 13
        }
    }
}

/// The weekday that starts a local weekly window (budget progress, weekly digest).
///
/// Benchmarked against TokenBar's "Week Start Day" setting and ccusage's week
/// alignment. Local windows are Monday-based by default to match the calendar
/// week; Sunday is offered to align with some provider dashboards.
public enum WeekStartDay: Int, Codable, CaseIterable, Sendable {
    case sunday = 1
    case monday = 2
    case tuesday = 3
    case wednesday = 4
    case thursday = 5
    case friday = 6
    case saturday = 7

    /// Maps to `Calendar`'s weekday component (1 = Sunday ... 7 = Saturday).
    public var calendarWeekday: Int { rawValue }

    public var label: String {
        switch self {
        case .sunday: return "Sunday"
        case .monday: return "Monday"
        case .tuesday: return "Tuesday"
        case .wednesday: return "Wednesday"
        case .thursday: return "Thursday"
        case .friday: return "Friday"
        case .saturday: return "Saturday"
        }
    }

    /// Days before the given weekday to roll back to this week's start.
    public func daysBefore(_ weekday: Int) -> Int {
        (weekday - rawValue + 7) % 7
    }
}

/// What the primary provider's detailed/compact menu bar segment shows.
///
/// Benchmarked against TokenBar's menu-bar title options (remaining quota vs
/// today's tokens vs cost). `remainingPercent` is the default; the other two
/// fall back to remaining percent when the matching local value is absent.
/// Whether a limit is shown as what is left or what has been used.
///
/// The app showed remaining and every provider dashboard shows used, so "85%" in one place and
/// "15%" in the other described the same window — and a bare number never said which it was.
public enum CapacityPercentDisplay: String, Codable, CaseIterable, Sendable {
    case remaining = "Remaining"
    case used = "Used"

    /// The number to show. Risk and ordering keep using the remaining value either way.
    public func shown(remaining: Int, used: Int?) -> Int {
        switch self {
        case .remaining: return remaining
        case .used: return used ?? min(max(100 - remaining, 0), 100)
        }
    }

    /// A stored remaining-fraction trend (0...1) turned the same way as the number beside it, so
    /// in Used mode the line rises as the limit is consumed instead of falling while the number rises.
    public func shownTrend(remainingFractions: [Double]) -> [Double] {
        switch self {
        case .remaining: return remainingFractions
        case .used: return remainingFractions.map { 1 - $0 }
        }
    }
}

public enum MenuBarPrimaryMetric: String, Codable, CaseIterable, Sendable {
    case remainingPercent = "Remaining percent"
    case todayTokens = "Today tokens"
    case todayCost = "Today cost"
}


public enum DataConfidence: String, Codable, CaseIterable, Identifiable, Sendable {
    case high
    case medium
    case low
    case manual

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .high: return "High"
        case .medium: return "Medium"
        case .low: return "Low"
        case .manual: return "Manual"
        }
    }
}

public enum UsageDataSource: String, Codable, CaseIterable, Identifiable, Sendable {
    case officialStatusline
    case officialTelemetry
    case officialManagementAPI
    case officialUsageAPI
    case webUsage
    case localLog
    case experimentalCLI
    case manual
    case estimated
    case mock
    case unknown

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .officialStatusline: return "official statusline"
        case .officialTelemetry: return "official telemetry"
        case .officialManagementAPI: return "official management API (future)"
        case .officialUsageAPI: return "official usage API"
        case .webUsage: return "limit hints"
        case .localLog: return "local log"
        case .experimentalCLI: return "experimental CLI (unofficial)"
        case .manual: return "manual"
        case .estimated: return "est."
        case .mock: return "mock"
        case .unknown: return "unknown"
        }
    }
}

public struct UsageEvent: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var provider: Provider
    public var model: String?
    public var timestamp: Date
    public var inputTokens: Int
    public var outputTokens: Int
    public var cacheReadTokens: Int
    public var cacheCreationTokens: Int
    public var reasoningTokens: Int
    public var toolTokens: Int
    public var requestCount: Int
    public var estimatedCostUSD: Decimal?
    public var source: String
    public var dataSource: UsageDataSource
    public var isEstimated: Bool
    public var isExperimental: Bool
    public var authType: String?
    public var durationMS: Int?
    public var totalTokensOverride: Int?
    /// Workspace label for local-activity rollups (opencode only today). Holds the
    /// workspace *folder name* — never a full path — and is excluded from exports.
    public var projectLabel: String?
    /// The source's own identity for this event when it has one — a Claude Code message ID — so a
    /// reading of the same message taken on a later refresh replaces the earlier one instead of
    /// being stored beside it. Never exported.
    public var sourceEventID: String?

    public init(
        id: UUID = UUID(),
        provider: Provider,
        model: String? = nil,
        timestamp: Date = Date(),
        inputTokens: Int = 0,
        outputTokens: Int = 0,
        cacheReadTokens: Int = 0,
        cacheCreationTokens: Int = 0,
        reasoningTokens: Int = 0,
        toolTokens: Int = 0,
        requestCount: Int = 1,
        estimatedCostUSD: Decimal? = nil,
        source: String,
        dataSource: UsageDataSource = .unknown,
        isEstimated: Bool = false,
        isExperimental: Bool = false,
        authType: String? = nil,
        durationMS: Int? = nil,
        totalTokensOverride: Int? = nil,
        projectLabel: String? = nil
    ) {
        self.id = id
        self.provider = provider
        self.model = model
        self.timestamp = timestamp
        self.inputTokens = Self.count(inputTokens)
        self.outputTokens = Self.count(outputTokens)
        self.cacheReadTokens = Self.count(cacheReadTokens)
        self.cacheCreationTokens = Self.count(cacheCreationTokens)
        self.reasoningTokens = Self.count(reasoningTokens)
        self.toolTokens = Self.count(toolTokens)
        self.requestCount = Self.count(requestCount)
        self.estimatedCostUSD = estimatedCostUSD
        self.source = source
        self.dataSource = dataSource
        self.isEstimated = isEstimated
        self.isExperimental = isExperimental
        self.authType = authType
        self.durationMS = durationMS
        self.totalTokensOverride = totalTokensOverride.map(Self.count)
        self.projectLabel = projectLabel
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case provider
        case model
        case timestamp
        case inputTokens
        case outputTokens
        case cacheReadTokens
        case cacheCreationTokens
        case reasoningTokens
        case toolTokens
        case requestCount
        case estimatedCostUSD
        case source
        case dataSource
        case isEstimated
        case isExperimental
        case authType
        case durationMS
        case totalTokensOverride
        case projectLabel
        case sourceEventID
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
            provider: try container.decode(Provider.self, forKey: .provider),
            model: try container.decodeIfPresent(String.self, forKey: .model),
            timestamp: try container.decodeIfPresent(Date.self, forKey: .timestamp) ?? Date(),
            inputTokens: try container.decodeIfPresent(Int.self, forKey: .inputTokens) ?? 0,
            outputTokens: try container.decodeIfPresent(Int.self, forKey: .outputTokens) ?? 0,
            cacheReadTokens: try container.decodeIfPresent(Int.self, forKey: .cacheReadTokens) ?? 0,
            cacheCreationTokens: try container.decodeIfPresent(Int.self, forKey: .cacheCreationTokens) ?? 0,
            reasoningTokens: try container.decodeIfPresent(Int.self, forKey: .reasoningTokens) ?? 0,
            toolTokens: try container.decodeIfPresent(Int.self, forKey: .toolTokens) ?? 0,
            requestCount: try container.decodeIfPresent(Int.self, forKey: .requestCount) ?? 1,
            estimatedCostUSD: try container.decodeIfPresent(Decimal.self, forKey: .estimatedCostUSD),
            source: try container.decodeIfPresent(String.self, forKey: .source) ?? "unknown",
            dataSource: try container.decodeIfPresent(UsageDataSource.self, forKey: .dataSource) ?? .unknown,
            isEstimated: try container.decodeIfPresent(Bool.self, forKey: .isEstimated) ?? false,
            isExperimental: try container.decodeIfPresent(Bool.self, forKey: .isExperimental) ?? false,
            authType: try container.decodeIfPresent(String.self, forKey: .authType),
            durationMS: try container.decodeIfPresent(Int.self, forKey: .durationMS),
            totalTokensOverride: try container.decodeIfPresent(Int.self, forKey: .totalTokensOverride),
            projectLabel: try container.decodeIfPresent(String.self, forKey: .projectLabel)
        )
        self.sourceEventID = try container.decodeIfPresent(String.self, forKey: .sourceEventID)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(provider, forKey: .provider)
        try container.encodeIfPresent(model, forKey: .model)
        try container.encode(timestamp, forKey: .timestamp)
        try container.encode(inputTokens, forKey: .inputTokens)
        try container.encode(outputTokens, forKey: .outputTokens)
        try container.encode(cacheReadTokens, forKey: .cacheReadTokens)
        try container.encode(cacheCreationTokens, forKey: .cacheCreationTokens)
        try container.encode(reasoningTokens, forKey: .reasoningTokens)
        try container.encode(toolTokens, forKey: .toolTokens)
        try container.encode(requestCount, forKey: .requestCount)
        try container.encodeIfPresent(estimatedCostUSD, forKey: .estimatedCostUSD)
        try container.encode(source, forKey: .source)
        try container.encode(dataSource, forKey: .dataSource)
        try container.encode(isEstimated, forKey: .isEstimated)
        try container.encode(isExperimental, forKey: .isExperimental)
        try container.encodeIfPresent(authType, forKey: .authType)
        try container.encodeIfPresent(durationMS, forKey: .durationMS)
        try container.encodeIfPresent(totalTokensOverride, forKey: .totalTokensOverride)
        try container.encodeIfPresent(projectLabel, forKey: .projectLabel)
        try container.encodeIfPresent(sourceEventID, forKey: .sourceEventID)
    }

    /// No event is anywhere near a trillion tokens. A broken count must not overflow the sums built on it.
    private static func count(_ value: Int) -> Int { min(max(value, 0), 1_000_000_000_000) }

    private var componentTokenTotal: Int {
        inputTokens + outputTokens + cacheReadTokens + cacheCreationTokens + reasoningTokens + toolTokens
    }

    public var totalTokens: Int {
        if let totalTokensOverride { return max(totalTokensOverride, 0) }
        return componentTokenTotal
    }

    public var cacheTokens: Int { cacheReadTokens + cacheCreationTokens }

    /// Tokens that represent new work: everything except cache reads.
    ///
    /// A cache read is context being re-sent, billed at a fraction of a fresh token and utterly
    /// dominant by volume — measured on real local logs it was 98% of a Claude Code day and 99% of
    /// an opencode one, turning "today" into 599M when 12M was new. As a headline that reads as a
    /// broken counter, and as a budget it is worse than useless: any token budget is blown on the
    /// first conversation.
    ///
    /// So anything that answers *how much did I do* — goals, budgets, milestones, the menu bar's
    /// today figure — uses this. History's totals, the model breakdown, and the export keep every
    /// token, because full accounting is exactly what those surfaces are for.
    public var workingTokens: Int {
        // An override replaces the *total*, not the breakdown. Codex reports both — `usage.total`
        // alongside `usage.cached` — so treating the override as opaque counted its cache reads as
        // new work, and a single Codex conversation could blow a daily budget with ~90% re-sent
        // context. Where a source really has no breakdown its cache read is zero and this is a
        // no-op, which is the case the opaque reading was written for.
        if totalTokensOverride != nil { return max(totalTokens - cacheReadTokens, 0) }
        return max(componentTokenTotal - cacheReadTokens, 0)
    }

    public var isWebQuotaComparable: Bool {
        !(provider == .codex && dataSource == .localLog && isExperimental)
    }
}

public enum LimitWindowKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case fiveHour
    case weekly
    case monthly
    case dailyRequests

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .fiveHour: return "5h"
        case .weekly: return "Week"
        case .monthly: return "Month"
        case .dailyRequests: return "Daily"
        }
    }

    public var displayName: String {
        switch self {
        case .fiveHour: return "5-hour window"
        case .weekly: return "Weekly window"
        case .monthly: return "Monthly window"
        case .dailyRequests: return "Daily requests"
        }
    }
}

public struct LimitWindow: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var kind: LimitWindowKind
    public var name: String
    public var usedPercent: Int?
    public var resetAt: Date?
    public var label: String
    public var confidence: DataConfidence
    public var providerWindowID: String?
    public var durationMinutes: Int?
    /// When the provider reported this window, if that is known apart from the snapshot. A Codex log can
    /// gain usage rows after its last quota row, and the newer usage must not make the quota look newer.
    public var observedAt: Date?

    public var remainingPercent: Int? {
        usedPercent.map { min(max(100 - $0, 0), 100) }
    }

    public init(
        kind: LimitWindowKind,
        name: String? = nil,
        usedPercent: Int? = nil,
        resetAt: Date? = nil,
        label: String? = nil,
        confidence: DataConfidence = .low,
        providerWindowID: String? = nil,
        durationMinutes: Int? = nil,
        observedAt: Date? = nil
    ) {
        let normalizedProviderWindowID = Self.normalizedProviderWindowID(providerWindowID)
        let normalizedDuration = durationMinutes.flatMap { $0 > 0 ? $0 : nil }
        self.kind = kind
        self.id = Self.makeID(kind: kind, providerWindowID: normalizedProviderWindowID, durationMinutes: normalizedDuration)
        self.name = name ?? Self.displayName(kind: kind, durationMinutes: normalizedDuration)
        self.usedPercent = usedPercent.map { min(max($0, 0), 100) }
        self.resetAt = resetAt
        self.label = label ?? Self.label(kind: kind, durationMinutes: normalizedDuration)
        self.confidence = confidence
        self.providerWindowID = normalizedProviderWindowID
        self.durationMinutes = normalizedDuration
        self.observedAt = observedAt
    }

    private static func makeID(kind: LimitWindowKind, providerWindowID: String?, durationMinutes: Int?) -> String {
        [providerWindowID ?? kind.rawValue, durationMinutes.map(String.init)].compactMap { $0 }.joined(separator: "-")
    }

    private static func label(kind: LimitWindowKind, durationMinutes: Int?) -> String {
        guard let durationMinutes else { return kind.label }
        if durationMinutes < 60 { return "\(durationMinutes)m" }
        if durationMinutes < 1_440, durationMinutes % 60 == 0 { return "\(durationMinutes / 60)h" }
        if durationMinutes % 1_440 == 0 { return "\(durationMinutes / 1_440)d" }
        return "\(durationMinutes)min"
    }

    private static func displayName(kind: LimitWindowKind, durationMinutes: Int?) -> String {
        guard let durationMinutes else { return kind.displayName }
        return "\(label(kind: kind, durationMinutes: durationMinutes)) rolling window"
    }

    private static func normalizedProviderWindowID(_ value: String?) -> String? {
        guard let value else { return nil }
        let normalizedCharacters = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().unicodeScalars.map { scalar -> String in
            switch scalar.value {
            case 48...57, 97...122:
                return String(scalar)
            case 45, 46, 95:
                return String(scalar)
            default:
                return "-"
            }
        }
        let normalized = normalizedCharacters.joined()
            .split(separator: "-", omittingEmptySubsequences: true)
            .joined(separator: "-")
        guard (1...64).contains(normalized.utf8.count) else { return nil }
        return normalized
    }
}

public enum ProviderFreshnessState: String, Codable, Equatable, Sendable {
    case live
    case idleValid
    case stale
    case disconnected
}

public struct ProviderBalance: Codable, Equatable, Sendable {
    public var currency: String
    public var totalBalance: Decimal?
    public var grantedBalance: Decimal?
    public var toppedUpBalance: Decimal
    public var capturedAt: Date

    public init(currency: String, totalBalance: Decimal? = nil, grantedBalance: Decimal? = nil, toppedUpBalance: Decimal, capturedAt: Date = Date()) {
        self.currency = currency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.totalBalance = totalBalance
        self.grantedBalance = grantedBalance
        self.toppedUpBalance = max(toppedUpBalance, 0)
        self.capturedAt = capturedAt
    }
}

public struct ProviderSnapshot: Codable, Equatable, Identifiable, Sendable {
    public var id: Provider { provider }
    public var provider: Provider
    public var updatedAt: Date
    public var fiveHour: LimitWindow?
    public var monthly: LimitWindow?
    public var weekly: LimitWindow?
    public var dailyRequestsUsed: Int?
    public var dailyRequestsLimit: Int?
    public var todayTokens: Int
    /// How much of `todayTokens` was re-sent cached context. Zero when the source does not say,
    /// in which case `todayWorkingTokens` falls back to the full total rather than guessing.
    public var todayCacheReadTokens: Int
    public var todayCostUSD: Decimal?
    public var confidence: DataConfidence
    public var dataSource: UsageDataSource
    public var isExperimental: Bool
    public var isStale: Bool
    public var statusMessage: String?
    public var model: String?
    public var contextWindowUsedPercent: Int?
    public var events: [UsageEvent]
    public var balance: ProviderBalance?
    /// Credit-metered usage (Kiro). Not tokens and not currency; kept separate so it is never
    /// formatted as either.
    public var creditsUsed: Decimal?

    public init(
        provider: Provider,
        updatedAt: Date = Date(),
        fiveHour: LimitWindow? = nil,
        monthly: LimitWindow? = nil,
        weekly: LimitWindow? = nil,
        dailyRequestsUsed: Int? = nil,
        dailyRequestsLimit: Int? = nil,
        todayTokens: Int = 0,
        todayCacheReadTokens: Int = 0,
        todayCostUSD: Decimal? = nil,
        confidence: DataConfidence = .low,
        dataSource: UsageDataSource = .unknown,
        isExperimental: Bool = false,
        isStale: Bool = false,
        statusMessage: String? = nil,
        model: String? = nil,
        contextWindowUsedPercent: Int? = nil,
        events: [UsageEvent] = [],
        balance: ProviderBalance? = nil,
        creditsUsed: Decimal? = nil
    ) {
        self.provider = provider
        self.updatedAt = updatedAt
        self.fiveHour = fiveHour
        self.monthly = monthly
        self.weekly = weekly
        self.dailyRequestsUsed = dailyRequestsUsed.map { max($0, 0) }
        self.dailyRequestsLimit = dailyRequestsLimit.map { max($0, 0) }
        self.todayTokens = max(todayTokens, 0)
        self.todayCacheReadTokens = min(max(todayCacheReadTokens, 0), max(todayTokens, 0))
        self.todayCostUSD = todayCostUSD
        self.confidence = confidence
        self.dataSource = dataSource
        self.isExperimental = isExperimental
        self.isStale = isStale
        self.statusMessage = statusMessage
        self.model = model
        self.contextWindowUsedPercent = contextWindowUsedPercent.map { min(max($0, 0), 100) }
        self.events = events
        self.balance = balance
        self.creditsUsed = creditsUsed.map { max($0, 0) }
    }

    private enum CodingKeys: String, CodingKey {
        case provider
        case updatedAt
        case fiveHour
        case monthly
        case weekly
        case dailyRequestsUsed
        case dailyRequestsLimit
        case todayTokens
        case todayCacheReadTokens
        case todayCostUSD
        case confidence
        case dataSource
        case isExperimental
        case isStale
        case statusMessage
        case model
        case contextWindowUsedPercent
        case events
        case balance
        case creditsUsed
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            provider: try container.decode(Provider.self, forKey: .provider),
            updatedAt: try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date(),
            fiveHour: try container.decodeIfPresent(LimitWindow.self, forKey: .fiveHour),
            monthly: try container.decodeIfPresent(LimitWindow.self, forKey: .monthly),
            weekly: try container.decodeIfPresent(LimitWindow.self, forKey: .weekly),
            dailyRequestsUsed: try container.decodeIfPresent(Int.self, forKey: .dailyRequestsUsed),
            dailyRequestsLimit: try container.decodeIfPresent(Int.self, forKey: .dailyRequestsLimit),
            todayTokens: try container.decodeIfPresent(Int.self, forKey: .todayTokens) ?? 0,
            todayCacheReadTokens: try container.decodeIfPresent(Int.self, forKey: .todayCacheReadTokens) ?? 0,
            todayCostUSD: try container.decodeIfPresent(Decimal.self, forKey: .todayCostUSD),
            confidence: try container.decodeIfPresent(DataConfidence.self, forKey: .confidence) ?? .low,
            dataSource: try container.decodeIfPresent(UsageDataSource.self, forKey: .dataSource) ?? .unknown,
            isExperimental: try container.decodeIfPresent(Bool.self, forKey: .isExperimental) ?? false,
            isStale: try container.decodeIfPresent(Bool.self, forKey: .isStale) ?? false,
            statusMessage: try container.decodeIfPresent(String.self, forKey: .statusMessage),
            model: try container.decodeIfPresent(String.self, forKey: .model),
            contextWindowUsedPercent: try container.decodeIfPresent(Int.self, forKey: .contextWindowUsedPercent),
            events: try container.decodeIfPresent([UsageEvent].self, forKey: .events) ?? [],
            balance: try container.decodeIfPresent(ProviderBalance.self, forKey: .balance),
            creditsUsed: try container.decodeIfPresent(Decimal.self, forKey: .creditsUsed)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(provider, forKey: .provider)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encodeIfPresent(fiveHour, forKey: .fiveHour)
        try container.encodeIfPresent(monthly, forKey: .monthly)
        try container.encodeIfPresent(weekly, forKey: .weekly)
        try container.encodeIfPresent(dailyRequestsUsed, forKey: .dailyRequestsUsed)
        try container.encodeIfPresent(dailyRequestsLimit, forKey: .dailyRequestsLimit)
        try container.encode(todayTokens, forKey: .todayTokens)
        try container.encode(todayCacheReadTokens, forKey: .todayCacheReadTokens)
        try container.encodeIfPresent(todayCostUSD, forKey: .todayCostUSD)
        try container.encode(confidence, forKey: .confidence)
        try container.encode(dataSource, forKey: .dataSource)
        try container.encode(isExperimental, forKey: .isExperimental)
        try container.encode(isStale, forKey: .isStale)
        try container.encodeIfPresent(statusMessage, forKey: .statusMessage)
        try container.encodeIfPresent(model, forKey: .model)
        try container.encodeIfPresent(contextWindowUsedPercent, forKey: .contextWindowUsedPercent)
        try container.encode(events, forKey: .events)
        try container.encodeIfPresent(balance, forKey: .balance)
        try container.encodeIfPresent(creditsUsed, forKey: .creditsUsed)
    }

    public var dailyRequestsPercent: Int? {
        guard let used = dailyRequestsUsed, let limit = dailyRequestsLimit, limit > 0 else { return nil }
        return min(max(Int((Double(used) / Double(limit) * 100).rounded()), 0), 100)
    }

    /// Today's tokens with re-sent cached context taken out — see ``UsageEvent/workingTokens``.
    /// Equals `todayTokens` when the source reports no cache split, so a provider that cannot
    /// break its total down is never made to look smaller than it is.
    public var todayWorkingTokens: Int {
        max(todayTokens - todayCacheReadTokens, 0)
    }

    public var primaryUsedPercent: Int? {
        if let fiveHour = fiveHour?.usedPercent { return fiveHour }
        if let dailyRequestsPercent { return dailyRequestsPercent }
        if let weekly = weekly?.usedPercent { return weekly }
        return monthly?.usedPercent
    }

    public var isCodexLocalLogOnly: Bool {
        provider == .codex && dataSource == .localLog && isExperimental
    }

    public var isWebQuotaComparable: Bool {
        !(provider == .codex && dataSource == .localLog && isExperimental)
    }

    public var freshnessState: ProviderFreshnessState {
        freshnessState(now: Date())
    }

    /// Cycle-aware freshness: distinguishes an idle provider whose active quota window or today's
    /// local ledger is still valid from genuinely stale or disconnected sources.
    public func freshnessState(now: Date) -> ProviderFreshnessState {
        let hasAnyReading = !events.isEmpty
            || primaryUsedPercent != nil
            || dailyRequestsUsed != nil
            || contextWindowUsedPercent != nil
            || balance != nil
            || todayTokens > 0
        if statusMessage == "Disabled" || (dataSource == .unknown && !hasAnyReading) {
            return .disconnected
        }
        if !isStale {
            return .live
        }
        let hasActiveResetWindow = [fiveHour, weekly, monthly]
            .compactMap { $0?.resetAt }
            .contains { $0 > now }
        let hasTodayActivity = todayTokens > 0 && Calendar.current.isDate(updatedAt, inSameDayAs: now)
        if hasActiveResetWindow || hasTodayActivity {
            return .idleValid
        }
        return .stale
    }
}

public struct DeepSeekBalanceSettings: Codable, Equatable, Sendable {
    public var manualFallbackEnabled: Bool
    public var manualBalanceText: String
    public var manualCurrency: String
    public var manualCapturedAt: Date?
    public var lowBalanceThreshold: Decimal

    public init(
        manualFallbackEnabled: Bool = false,
        manualBalanceText: String = "",
        manualCurrency: String = "USD",
        manualCapturedAt: Date? = nil,
        lowBalanceThreshold: Decimal = 5
    ) {
        self.manualFallbackEnabled = manualFallbackEnabled
        self.manualBalanceText = manualBalanceText
        self.manualCurrency = manualCurrency.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.manualCapturedAt = manualCapturedAt
        self.lowBalanceThreshold = max(lowBalanceThreshold, 0)
    }
}

public enum XAIUsageSource: String, Codable, CaseIterable, Sendable {
    case managementSetup
    case experimentalOpenCodeBarCLI

    public var isExperimental: Bool {
        self == .experimentalOpenCodeBarCLI
    }
}

/// Opt-in consent for reading Kiro's stored bearer token to call the official
/// `GetUsageLimits` API. Default-off; only integer `1` is retained so a future contract change
/// cannot silently inherit consent. The token is used in-memory for one request and is never
/// logged, persisted, diagnosed, or exported.
public struct KiroSettings: Codable, Equatable, Sendable {
    public static let usageLimitsConsentVersionCurrent = 1

    public var usageLimitsConsentVersion: Int?

    public var usageLimitsEnabled: Bool {
        usageLimitsConsentVersion == Self.usageLimitsConsentVersionCurrent
    }

    public init(usageLimitsConsentVersion: Int? = nil) {
        self.usageLimitsConsentVersion =
            usageLimitsConsentVersion == Self.usageLimitsConsentVersionCurrent
            ? Self.usageLimitsConsentVersionCurrent
            : nil
    }

    private enum CodingKeys: String, CodingKey {
        case usageLimitsConsentVersion
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(usageLimitsConsentVersion: try container.decodeIfPresent(Int.self, forKey: .usageLimitsConsentVersion))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(usageLimitsConsentVersion, forKey: .usageLimitsConsentVersion)
    }
}

/// Opt-in consent for reading opencode's stored access token to observe Zen/Go rate-limit
/// headers. Default-off. Unlike Kiro's read-only usage API, opencode exposes remaining quota
/// only through `ratelimit-*` response headers, so a probe request is required and may itself
/// count against the plan. That trade-off is stated in the UI before consent.
public struct OpenCodeSettings: Codable, Equatable, Sendable {
    public static let rateLimitConsentVersionCurrent = 1

    public var rateLimitConsentVersion: Int?

    public var rateLimitProbeEnabled: Bool {
        rateLimitConsentVersion == Self.rateLimitConsentVersionCurrent
    }

    public init(rateLimitConsentVersion: Int? = nil) {
        self.rateLimitConsentVersion =
            rateLimitConsentVersion == Self.rateLimitConsentVersionCurrent
            ? Self.rateLimitConsentVersionCurrent
            : nil
    }

    private enum CodingKeys: String, CodingKey {
        case rateLimitConsentVersion
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(rateLimitConsentVersion: try container.decodeIfPresent(Int.self, forKey: .rateLimitConsentVersion))
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(rateLimitConsentVersion, forKey: .rateLimitConsentVersion)
    }
}

/// Opt-in consent for the experimental server usage probes (Claude OAuth usage, Codex wham
/// usage, Grok plan label). Default-off. Each probe reads only an access token from the
/// provider's own CLI credential file, keeps it in memory for a single request, and never
/// touches refresh tokens, cookies, or API keys. Results are labeled EXPERIMENTAL/UNOFFICIAL.
public struct ExperimentalUsageSettings: Codable, Equatable, Sendable {
    public static let claudeConsentVersionCurrent = 1
    public static let codexConsentVersionCurrent = 1
    public static let grokTierConsentVersionCurrent = 1

    public var claudeConsentVersion: Int?
    public var codexConsentVersion: Int?
    public var grokTierConsentVersion: Int?

    public var claudeProbeEnabled: Bool {
        claudeConsentVersion == Self.claudeConsentVersionCurrent
    }

    public var codexProbeEnabled: Bool {
        codexConsentVersion == Self.codexConsentVersionCurrent
    }

    public var grokTierProbeEnabled: Bool {
        grokTierConsentVersion == Self.grokTierConsentVersionCurrent
    }

    public init(
        claudeConsentVersion: Int? = nil,
        codexConsentVersion: Int? = nil,
        grokTierConsentVersion: Int? = nil
    ) {
        self.claudeConsentVersion = claudeConsentVersion == Self.claudeConsentVersionCurrent ? Self.claudeConsentVersionCurrent : nil
        self.codexConsentVersion = codexConsentVersion == Self.codexConsentVersionCurrent ? Self.codexConsentVersionCurrent : nil
        self.grokTierConsentVersion = grokTierConsentVersion == Self.grokTierConsentVersionCurrent ? Self.grokTierConsentVersionCurrent : nil
    }

    private enum CodingKeys: String, CodingKey {
        case claudeConsentVersion
        case codexConsentVersion
        case grokTierConsentVersion
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            claudeConsentVersion: try container.decodeIfPresent(Int.self, forKey: .claudeConsentVersion),
            codexConsentVersion: try container.decodeIfPresent(Int.self, forKey: .codexConsentVersion),
            grokTierConsentVersion: try container.decodeIfPresent(Int.self, forKey: .grokTierConsentVersion)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(claudeConsentVersion, forKey: .claudeConsentVersion)
        try container.encodeIfPresent(codexConsentVersion, forKey: .codexConsentVersion)
        try container.encodeIfPresent(grokTierConsentVersion, forKey: .grokTierConsentVersion)
    }
}

public struct XAISettings: Codable, Equatable, Sendable {
    public static let experimentalOAuthWeeklyConsentVersionCurrent = 1
    public var teamID: String
    public var managementAPIKeyConfigured: Bool
    public var managementAPILookbackDays: Int
    public var prepaidBalanceAlertsEnabled: Bool
    public var prepaidBalanceAlertThresholdUSD: Decimal
    public var usageSource: XAIUsageSource
    /// Opt-in manual weekly remaining percentage observed from Grok UI
    /// (for example "Weekly limit: 64%"). TokenPilot never reads Grok
    /// auth/session files to auto-fetch this value.
    public var weeklySnapshotEnabled: Bool
    public var weeklyRemainingPercent: Int
    public var weeklyResetText: String
    public var weeklySnapshotCapturedAt: Date?
    /// Explicit experimental OAuth weekly consent. Default-off; only integer `1` is retained.
    public var experimentalOAuthWeeklyConsentVersion: Int?

    public init(
        teamID: String = "",
        managementAPIKeyConfigured: Bool = false,
        managementAPILookbackDays: Int = 30,
        prepaidBalanceAlertsEnabled: Bool = false,
        prepaidBalanceAlertThresholdUSD: Decimal = 5,
        usageSource: XAIUsageSource = .managementSetup,
        weeklySnapshotEnabled: Bool = false,
        weeklyRemainingPercent: Int = 0,
        weeklyResetText: String = "",
        weeklySnapshotCapturedAt: Date? = nil,
        experimentalOAuthWeeklyConsentVersion: Int? = nil
    ) {
        self.teamID = teamID.trimmingCharacters(in: .whitespacesAndNewlines)
        self.managementAPIKeyConfigured = managementAPIKeyConfigured
        self.managementAPILookbackDays = min(max(managementAPILookbackDays, 1), 366)
        self.prepaidBalanceAlertsEnabled = prepaidBalanceAlertsEnabled
        self.prepaidBalanceAlertThresholdUSD = max(prepaidBalanceAlertThresholdUSD, 0)
        self.usageSource = usageSource
        self.weeklySnapshotEnabled = weeklySnapshotEnabled
        self.weeklyRemainingPercent = min(max(weeklyRemainingPercent, 0), 100)
        self.weeklyResetText = weeklyResetText.trimmingCharacters(in: .whitespacesAndNewlines)
        self.weeklySnapshotCapturedAt = weeklySnapshotCapturedAt
        self.experimentalOAuthWeeklyConsentVersion =
            experimentalOAuthWeeklyConsentVersion == Self.experimentalOAuthWeeklyConsentVersionCurrent
            ? Self.experimentalOAuthWeeklyConsentVersionCurrent
            : nil
    }

    private enum CodingKeys: String, CodingKey {
        case teamID
        case managementAPIKeyConfigured
        case managementAPILookbackDays
        case prepaidBalanceAlertsEnabled
        case prepaidBalanceAlertThresholdUSD
        case usageSource
        case weeklySnapshotEnabled
        case weeklyRemainingPercent
        case weeklyUsedPercent
        case weeklyResetText
        case weeklySnapshotCapturedAt
        case experimentalOAuthWeeklyConsentVersion
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            teamID: try container.decodeIfPresent(String.self, forKey: .teamID) ?? "",
            managementAPIKeyConfigured: try container.decodeIfPresent(Bool.self, forKey: .managementAPIKeyConfigured) ?? false,
            managementAPILookbackDays: try container.decodeIfPresent(Int.self, forKey: .managementAPILookbackDays) ?? 30,
            prepaidBalanceAlertsEnabled: try container.decodeIfPresent(Bool.self, forKey: .prepaidBalanceAlertsEnabled) ?? false,
            prepaidBalanceAlertThresholdUSD: try container.decodeIfPresent(Decimal.self, forKey: .prepaidBalanceAlertThresholdUSD) ?? 5,
            // Legacy experimental OpenCode Bar payloads stay normalized to the safe local setup path.
            usageSource: .managementSetup,
            weeklySnapshotEnabled: try container.decodeIfPresent(Bool.self, forKey: .weeklySnapshotEnabled) ?? false,
            weeklyRemainingPercent: try container.decodeIfPresent(Int.self, forKey: .weeklyRemainingPercent)
                ?? container.decodeIfPresent(Int.self, forKey: .weeklyUsedPercent)
                ?? 0,
            weeklyResetText: try container.decodeIfPresent(String.self, forKey: .weeklyResetText) ?? "",
            weeklySnapshotCapturedAt: try container.decodeIfPresent(Date.self, forKey: .weeklySnapshotCapturedAt),
            experimentalOAuthWeeklyConsentVersion: Self.decodeConsentLossily(from: container)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(teamID, forKey: .teamID)
        try container.encode(managementAPIKeyConfigured, forKey: .managementAPIKeyConfigured)
        try container.encode(managementAPILookbackDays, forKey: .managementAPILookbackDays)
        try container.encode(prepaidBalanceAlertsEnabled, forKey: .prepaidBalanceAlertsEnabled)
        try container.encode(prepaidBalanceAlertThresholdUSD, forKey: .prepaidBalanceAlertThresholdUSD)
        try container.encode(usageSource, forKey: .usageSource)
        try container.encode(weeklySnapshotEnabled, forKey: .weeklySnapshotEnabled)
        try container.encode(weeklyRemainingPercent, forKey: .weeklyRemainingPercent)
        try container.encode(weeklyResetText, forKey: .weeklyResetText)
        try container.encodeIfPresent(weeklySnapshotCapturedAt, forKey: .weeklySnapshotCapturedAt)
        if experimentalOAuthWeeklyConsentVersion == Self.experimentalOAuthWeeklyConsentVersionCurrent {
            try container.encode(Self.experimentalOAuthWeeklyConsentVersionCurrent, forKey: .experimentalOAuthWeeklyConsentVersion)
        }
    }
    /// Missing/null/non-integer/unsupported consent fails closed to nil without throwing or affecting sibling fields.
    private static func decodeConsentLossily(
        from container: KeyedDecodingContainer<CodingKeys>
    ) -> Int? {
        guard container.contains(.experimentalOAuthWeeklyConsentVersion) else { return nil }
        guard let value = try? container.decode(Int.self, forKey: .experimentalOAuthWeeklyConsentVersion) else {
            return nil
        }
        return value == experimentalOAuthWeeklyConsentVersionCurrent ? value : nil
    }
}

public struct ProviderLimitSample: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var provider: Provider
    public var timestamp: Date
    public var window: LimitWindowKind
    public var usedPercent: Int
    public var remainingPercent: Int
    public var confidence: DataConfidence
    public var source: String
    public var totalTokens: Int?

    public init(
        id: String? = nil,
        provider: Provider,
        timestamp: Date = Date(),
        window: LimitWindowKind,
        usedPercent: Int,
        remainingPercent: Int,
        confidence: DataConfidence = .low,
        source: String,
        totalTokens: Int? = nil
    ) {
        self.provider = provider
        self.timestamp = timestamp
        self.window = window
        self.usedPercent = min(max(usedPercent, 0), 100)
        self.remainingPercent = min(max(remainingPercent, 0), 100)
        self.confidence = confidence
        self.source = source
        self.totalTokens = totalTokens.map { max($0, 0) }
        self.id = id ?? "\(provider.rawValue)-\(window.rawValue)-\(Int(bounded: timestamp.timeIntervalSince1970))-\(self.usedPercent)"
    }
}



public enum AlertThreshold: String, Codable, CaseIterable, Identifiable, Sendable {
    case reset
    case fifty
    case eighty
    case hundred

    public var id: String { rawValue }

    public var percent: Int? {
        switch self {
        case .reset: return nil
        case .fifty: return 50
        case .eighty: return 80
        case .hundred: return 100
        }
    }

    public var shortLabel: String {
        switch self {
        case .reset: return "Reset"
        case .fifty: return "50"
        case .eighty: return "80"
        case .hundred: return "100"
        }
    }
}

public struct AlertRule: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var provider: Provider
    public var window: LimitWindowKind
    public var resetEnabled: Bool
    public var fiftyEnabled: Bool
    public var eightyEnabled: Bool
    public var hundredEnabled: Bool
    public var macOSEnabled: Bool
    public var telegramEnabled: Bool
    public var discordEnabled: Bool

    public init(
        provider: Provider,
        window: LimitWindowKind,
        resetEnabled: Bool = true,
        fiftyEnabled: Bool = false,
        eightyEnabled: Bool = true,
        hundredEnabled: Bool = true,
        macOSEnabled: Bool = true,
        telegramEnabled: Bool = false,
        discordEnabled: Bool = false
    ) {
        self.provider = provider
        self.window = window
        self.id = "\(provider.rawValue).\(window.rawValue)"
        self.resetEnabled = resetEnabled
        self.fiftyEnabled = fiftyEnabled
        self.eightyEnabled = eightyEnabled
        self.hundredEnabled = hundredEnabled
        self.macOSEnabled = macOSEnabled
        self.telegramEnabled = telegramEnabled
        self.discordEnabled = discordEnabled
    }

    public func isEnabled(_ threshold: AlertThreshold) -> Bool {
        switch threshold {
        case .reset: return resetEnabled
        case .fifty: return fiftyEnabled
        case .eighty: return eightyEnabled
        case .hundred: return hundredEnabled
        }
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case provider
        case window
        case resetEnabled
        case fiftyEnabled
        case eightyEnabled
        case hundredEnabled
        case macOSEnabled
        case telegramEnabled
        case discordEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        provider = try container.decode(Provider.self, forKey: .provider)
        window = try container.decode(LimitWindowKind.self, forKey: .window)
        id = try container.decodeIfPresent(String.self, forKey: .id) ?? "\(provider.rawValue).\(window.rawValue)"
        resetEnabled = try container.decodeIfPresent(Bool.self, forKey: .resetEnabled) ?? true
        fiftyEnabled = try container.decodeIfPresent(Bool.self, forKey: .fiftyEnabled) ?? false
        eightyEnabled = try container.decodeIfPresent(Bool.self, forKey: .eightyEnabled) ?? true
        hundredEnabled = try container.decodeIfPresent(Bool.self, forKey: .hundredEnabled) ?? true
        macOSEnabled = try container.decodeIfPresent(Bool.self, forKey: .macOSEnabled) ?? true
        telegramEnabled = try container.decodeIfPresent(Bool.self, forKey: .telegramEnabled) ?? false
        discordEnabled = try container.decodeIfPresent(Bool.self, forKey: .discordEnabled) ?? false
    }
}

public struct AlertEvent: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var provider: Provider
    public var window: LimitWindowKind
    public var threshold: AlertThreshold
    public var usedPercent: Int?
    public var resetAt: Date?
    public var resetCycleId: String
    public var title: String
    public var body: String
    public var createdAt: Date

    public init(
        id: UUID = UUID(),
        provider: Provider,
        window: LimitWindowKind,
        threshold: AlertThreshold,
        usedPercent: Int? = nil,
        resetAt: Date? = nil,
        resetCycleId: String,
        title: String,
        body: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.provider = provider
        self.window = window
        self.threshold = threshold
        self.usedPercent = usedPercent
        self.resetAt = resetAt
        self.resetCycleId = resetCycleId
        self.title = title
        self.body = body
        self.createdAt = createdAt
    }
}

public struct AlertDeliveryState: Codable, Equatable, Sendable {
    public var provider: Provider
    public var window: LimitWindowKind
    public var resetCycleId: String
    public var sentReset: Bool
    public var sent50: Bool
    public var sent80: Bool
    public var sent100: Bool
    public var lastUsedPercent: Int?
    public var lastResetAt: Date?
    public var lastSentAt: Date?

    public init(
        provider: Provider,
        window: LimitWindowKind,
        resetCycleId: String,
        sentReset: Bool = false,
        sent50: Bool = false,
        sent80: Bool = false,
        sent100: Bool = false,
        lastUsedPercent: Int? = nil,
        lastResetAt: Date? = nil,
        lastSentAt: Date? = nil
    ) {
        self.provider = provider
        self.window = window
        self.resetCycleId = resetCycleId
        self.sentReset = sentReset
        self.sent50 = sent50
        self.sent80 = sent80
        self.sent100 = sent100
        self.lastUsedPercent = lastUsedPercent
        self.lastResetAt = lastResetAt
        self.lastSentAt = lastSentAt
    }
}

public struct TelegramSettings: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var chatID: String
    public var connectionStatus: String
    public var lastTestSentAt: Date?

    public init(isEnabled: Bool = false, chatID: String = "", connectionStatus: String = "Not configured", lastTestSentAt: Date? = nil) {
        self.isEnabled = isEnabled
        self.chatID = chatID
        self.connectionStatus = connectionStatus
        self.lastTestSentAt = lastTestSentAt
    }
}

public struct DiscordSettings: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var connectionStatus: String
    public var lastTestSentAt: Date?

    public var webhookSummary: String {
        guard isEnabled else { return "No webhook" }
        let normalizedStatus = connectionStatus.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if normalizedStatus.isEmpty || normalizedStatus == "not configured" {
            return "Not connected"
        }
        if normalizedStatus.contains("connected") || normalizedStatus == "webhook saved securely" {
            return "Configured"
        }
        if normalizedStatus.contains("failed") {
            return "Invalid"
        }
        if normalizedStatus.contains("saved") {
            return "Saved"
        }
        return "Configured"
    }

    public init(isEnabled: Bool = false, connectionStatus: String = "Not configured", lastTestSentAt: Date? = nil) {
        self.isEnabled = isEnabled
        self.connectionStatus = connectionStatus
        self.lastTestSentAt = lastTestSentAt
    }
}

public enum TokenPilotLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case system
    case ko
    case en
    case zhHans = "zh-Hans"
    case zhHant = "zh-Hant"
    case ja

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return "System Default"
        case .ko: return "한국어"
        case .en: return "English"
        case .zhHans: return "简体中文"
        case .zhHant: return "繁體中文"
        case .ja: return "日本語"
        }
    }

    public var localeIdentifier: String? {
        switch self {
        case .system: return nil
        case .ko: return "ko"
        case .en: return "en"
        case .zhHans: return "zh-Hans"
        case .zhHant: return "zh-Hant"
        case .ja: return "ja"
        }
    }

    public var bundleCode: String? {
        localeIdentifier
    }
}

public struct LocalizationSettings: Codable, Equatable, Sendable {
    public var language: TokenPilotLanguage
    public var requiresRestartNoteShown: Bool

    public init(language: TokenPilotLanguage = .system, requiresRestartNoteShown: Bool = true) {
        self.language = language
        self.requiresRestartNoteShown = requiresRestartNoteShown
    }
}

public struct CodexManualSettings: Codable, Equatable, Sendable {
    public var planLabel: String
    public var fiveHourUsagePercentage: Int
    public var weeklyUsagePercentage: Int
    public var resetTimeText: String
    public var notes: String
    public var pastedStatusOutput: String
    public var confidence: DataConfidence
    public var webSnapshotEnabled: Bool
    public var webConnectorEnabled: Bool
    public var webTodayTokens: Int
    public var webSnapshotCapturedAt: Date?

    public init(
        planLabel: String = "Manual",
        fiveHourUsagePercentage: Int = 0,
        weeklyUsagePercentage: Int = 0,
        resetTimeText: String = "",
        notes: String = "",
        pastedStatusOutput: String = "",
        confidence: DataConfidence = .manual,
        webSnapshotEnabled: Bool = false,
        webConnectorEnabled: Bool = false,
        webTodayTokens: Int = 0,
        webSnapshotCapturedAt: Date? = nil
    ) {
        self.planLabel = planLabel
        self.fiveHourUsagePercentage = min(max(fiveHourUsagePercentage, 0), 100)
        self.weeklyUsagePercentage = min(max(weeklyUsagePercentage, 0), 100)
        self.resetTimeText = resetTimeText
        self.notes = notes
        self.pastedStatusOutput = pastedStatusOutput
        self.confidence = confidence
        self.webSnapshotEnabled = webSnapshotEnabled
        self.webConnectorEnabled = webConnectorEnabled
        self.webTodayTokens = max(webTodayTokens, 0)
        self.webSnapshotCapturedAt = webSnapshotCapturedAt
    }

    private enum CodingKeys: String, CodingKey {
        case planLabel
        case fiveHourUsagePercentage
        case weeklyUsagePercentage
        case resetTimeText
        case notes
        case pastedStatusOutput
        case confidence
        case webSnapshotEnabled
        case webConnectorEnabled
        case webTodayTokens
        case webSnapshotCapturedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            planLabel: try container.decodeIfPresent(String.self, forKey: .planLabel) ?? "Manual",
            fiveHourUsagePercentage: try container.decodeIfPresent(Int.self, forKey: .fiveHourUsagePercentage) ?? 0,
            weeklyUsagePercentage: try container.decodeIfPresent(Int.self, forKey: .weeklyUsagePercentage) ?? 0,
            resetTimeText: try container.decodeIfPresent(String.self, forKey: .resetTimeText) ?? "",
            notes: try container.decodeIfPresent(String.self, forKey: .notes) ?? "",
            pastedStatusOutput: try container.decodeIfPresent(String.self, forKey: .pastedStatusOutput) ?? "",
            confidence: try container.decodeIfPresent(DataConfidence.self, forKey: .confidence) ?? .manual,
            webSnapshotEnabled: try container.decodeIfPresent(Bool.self, forKey: .webSnapshotEnabled) ?? false,
            webConnectorEnabled: try container.decodeIfPresent(Bool.self, forKey: .webConnectorEnabled) ?? false,
            webTodayTokens: try container.decodeIfPresent(Int.self, forKey: .webTodayTokens) ?? 0,
            webSnapshotCapturedAt: try container.decodeIfPresent(Date.self, forKey: .webSnapshotCapturedAt)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(planLabel, forKey: .planLabel)
        try container.encode(fiveHourUsagePercentage, forKey: .fiveHourUsagePercentage)
        try container.encode(weeklyUsagePercentage, forKey: .weeklyUsagePercentage)
        try container.encode(resetTimeText, forKey: .resetTimeText)
        try container.encode(notes, forKey: .notes)
        try container.encode(pastedStatusOutput, forKey: .pastedStatusOutput)
        try container.encode(confidence, forKey: .confidence)
        try container.encode(webSnapshotEnabled, forKey: .webSnapshotEnabled)
        try container.encode(webConnectorEnabled, forKey: .webConnectorEnabled)
        try container.encode(webTodayTokens, forKey: .webTodayTokens)
        try container.encodeIfPresent(webSnapshotCapturedAt, forKey: .webSnapshotCapturedAt)
    }
}

public enum NotificationPermissionState: String, Codable, CaseIterable, Identifiable, Sendable {
    case notRequested = "Not requested"
    case granted = "Granted"
    case denied = "Denied"
    case unknown = "Unknown"

    public var id: String { rawValue }
}

public enum DisplayCurrency: String, Codable, CaseIterable, Identifiable, Sendable {
    case usd
    case krw
    case jpy
    case cny
    case eur

    public var id: String { rawValue }

    public var code: String {
        rawValue.uppercased()
    }

    public var symbol: String {
        switch self {
        case .usd: return "$"
        case .krw: return "₩"
        case .jpy: return "¥"
        case .cny: return "¥"
        case .eur: return "€"
        }
    }

    public var pickerLabel: String {
        "\(code) (\(symbol))"
    }

    public var approximateRateFromUSD: Decimal {
        switch self {
        case .usd: return 1
        case .krw: return 1_400
        case .jpy: return 155
        case .cny: return Decimal(string: "7.2") ?? 7
        case .eur: return Decimal(string: "0.92") ?? 1
        }
    }

    public var usesWholeUnits: Bool {
        self == .krw || self == .jpy
    }
}

public enum GlobalShortcutPreset: String, Codable, CaseIterable, Identifiable, Sendable {
    case cmdShiftSpace
    case cmdShiftT
    case optShiftT
    case ctrlOptT

    public var id: String { rawValue }

    public var displayLabel: String {
        switch self {
        case .cmdShiftSpace: return "⌘⇧Space"
        case .cmdShiftT: return "⌘⇧T"
        case .optShiftT: return "⌥⇧T"
        case .ctrlOptT: return "⌃⌥T"
        }
    }
}

public struct AppSettings: Codable, Equatable, Sendable {
    public var claudeEnabled: Bool
    public var codexEnabled: Bool
    public var geminiEnabled: Bool
    public var deepseekEnabled: Bool
    public var xaiEnabled: Bool
    public var opencodeEnabled: Bool
    public var kiroEnabled: Bool
    public var jetbrainsEnabled: Bool
    public var minimaxEnabled: Bool
    public var zaiEnabled: Bool
    public var openrouterEnabled: Bool
    public var commandcodeEnabled: Bool
    public var deepseekAPIKeyConfigured: Bool
    public var monitoredProviders: MonitoredProviderSettings
    public var menuBarDisplayTarget: Provider?
    public var menuBarProviderGrouping: MenuBarProviderGrouping
    public var menuBarMetricProviders: Set<Provider>
    public var menuBarDisplayStyle: MenuBarDisplayStyle
    public var menuBarPrimaryMetric: MenuBarPrimaryMetric
    public var menuBarSecondaryDisplayTarget: Provider?
    public var menuBarShowsSecondaryProvider: Bool
    public var menuBarTrendStyle: MenuBarTrendStyle
    public var menuBarWidthLimit: MenuBarWidthLimit
    public var capacityPercentDisplay: CapacityPercentDisplay
    public var claudeStatusFilePath: String
    public var claudeStatusFileBookmarkData: Data?
    public var geminiTelemetryLogPath: String
    public var geminiTelemetrySourceBookmarkData: Data?
    public var geminiDailyRequestCap: Int
    public var codexManual: CodexManualSettings
    public var globalNotificationsEnabled: Bool
    public var macOSNotificationsEnabled: Bool
    public var telegramNotificationsEnabled: Bool
    public var discordNotificationsEnabled: Bool
    public var notificationPermissionStatus: NotificationPermissionState
    public var telegram: TelegramSettings
    public var discord: DiscordSettings
    public var localization: LocalizationSettings
    public var alertRules: [AlertRule]
    public var deepSeekBalance: DeepSeekBalanceSettings
    public var xAI: XAISettings
    public var kiro: KiroSettings
    public var openCode: OpenCodeSettings
    public var experimentalUsage: ExperimentalUsageSettings
    public var showMockDataWhenDisconnected: Bool
    public var launchAtLogin: Bool
    public var refreshIntervalSeconds: Int
    public var menuBarHotkeyEnabled: Bool
    public var menuBarHotkeyPreset: GlobalShortcutPreset
    public var weeklyDigestEnabled: Bool
    public var dailyDigestEnabled: Bool
    public var weeklyDigestHour: Int
    public var weeklyDigestMinute: Int
    public var dailyDigestHour: Int
    public var dailyDigestMinute: Int
    public var weekStartDay: WeekStartDay
    public var budget: BudgetGuardrailSettings
    public var displayCurrency: DisplayCurrency
    public var alertsSnoozedUntil: Date?

    public static let defaultAntigravityStatuslinePath = "~/Library/Application Support/TokenPilot/antigravity-statusline.json"
    public static let legacyGeminiTelemetryPath = "~/.gemini/telemetry.log"

    public init(
        claudeEnabled: Bool = true,
        codexEnabled: Bool = true,
        geminiEnabled: Bool = true,
        deepseekEnabled: Bool = true,
        xaiEnabled: Bool = false,
        opencodeEnabled: Bool = true,
        kiroEnabled: Bool = true,
        jetbrainsEnabled: Bool = false,
        minimaxEnabled: Bool = false,
        zaiEnabled: Bool = false,
        openrouterEnabled: Bool = false,
        commandcodeEnabled: Bool = false,
        deepseekAPIKeyConfigured: Bool = false,
        claudeStatusFilePath: String = "~/Library/Application Support/TokenPilot/claude-statusline.json",
        claudeStatusFileBookmarkData: Data? = nil,
        geminiTelemetryLogPath: String = AppSettings.defaultAntigravityStatuslinePath,
        geminiTelemetrySourceBookmarkData: Data? = nil,
        geminiDailyRequestCap: Int = 1000,
        codexManual: CodexManualSettings = CodexManualSettings(),
        globalNotificationsEnabled: Bool = true,
        macOSNotificationsEnabled: Bool = true,
        telegramNotificationsEnabled: Bool = false,
        discordNotificationsEnabled: Bool = false,
        notificationPermissionStatus: NotificationPermissionState = .notRequested,
        telegram: TelegramSettings = TelegramSettings(),
        discord: DiscordSettings = DiscordSettings(),
        localization: LocalizationSettings = LocalizationSettings(),
        alertRules: [AlertRule] = AppSettings.defaultAlertRules,
        deepSeekBalance: DeepSeekBalanceSettings = DeepSeekBalanceSettings(),
        xAI: XAISettings = XAISettings(),
        kiro: KiroSettings = KiroSettings(),
        openCode: OpenCodeSettings = OpenCodeSettings(),
        experimentalUsage: ExperimentalUsageSettings = ExperimentalUsageSettings(),
        showMockDataWhenDisconnected: Bool = false,
        monitoredProviders: MonitoredProviderSettings = MonitoredProviderSettings(),
        menuBarDisplayTarget: Provider? = nil,
        menuBarProviderGrouping: MenuBarProviderGrouping = .separate,
        menuBarMetricProviders: Set<Provider> = Set(Provider.allCases),
        menuBarDisplayStyle: MenuBarDisplayStyle = .detailed,
        menuBarPrimaryMetric: MenuBarPrimaryMetric = .remainingPercent,
        menuBarSecondaryDisplayTarget: Provider? = nil,
        menuBarShowsSecondaryProvider: Bool = false,
        menuBarTrendStyle: MenuBarTrendStyle = .sparkline,
        menuBarWidthLimit: MenuBarWidthLimit = .standard,
        capacityPercentDisplay: CapacityPercentDisplay = .remaining,
        launchAtLogin: Bool = false,
        refreshIntervalSeconds: Int = 60,
        menuBarHotkeyEnabled: Bool = false,
        menuBarHotkeyPreset: GlobalShortcutPreset = .cmdShiftSpace,
        weeklyDigestEnabled: Bool = false,
        dailyDigestEnabled: Bool = false,
        weeklyDigestHour: Int = 9,
        weeklyDigestMinute: Int = 0,
        dailyDigestHour: Int = 18,
        dailyDigestMinute: Int = 0,
        weekStartDay: WeekStartDay = .monday,
        budget: BudgetGuardrailSettings = BudgetGuardrailSettings(),
        displayCurrency: DisplayCurrency = .usd,
        alertsSnoozedUntil: Date? = nil
    ) {
        self.claudeEnabled = claudeEnabled
        self.codexEnabled = codexEnabled
        self.geminiEnabled = geminiEnabled
        self.deepseekEnabled = deepseekEnabled
        self.xaiEnabled = xaiEnabled
        self.opencodeEnabled = opencodeEnabled
        self.kiroEnabled = kiroEnabled
        self.jetbrainsEnabled = jetbrainsEnabled
        self.minimaxEnabled = minimaxEnabled
        self.zaiEnabled = zaiEnabled
        self.openrouterEnabled = openrouterEnabled
        self.commandcodeEnabled = commandcodeEnabled
        self.deepseekAPIKeyConfigured = deepseekAPIKeyConfigured
        self.monitoredProviders = monitoredProviders
        self.menuBarDisplayTarget = menuBarDisplayTarget
        self.menuBarProviderGrouping = menuBarProviderGrouping
        self.menuBarMetricProviders = menuBarMetricProviders
        self.menuBarDisplayStyle = menuBarDisplayStyle
        self.menuBarPrimaryMetric = menuBarPrimaryMetric
        self.menuBarSecondaryDisplayTarget = menuBarSecondaryDisplayTarget
        self.menuBarShowsSecondaryProvider = menuBarShowsSecondaryProvider
        self.menuBarTrendStyle = menuBarTrendStyle
        self.menuBarWidthLimit = menuBarWidthLimit
        self.capacityPercentDisplay = capacityPercentDisplay
        self.claudeStatusFilePath = claudeStatusFilePath
        self.claudeStatusFileBookmarkData = claudeStatusFileBookmarkData
        self.geminiTelemetryLogPath = geminiTelemetryLogPath
        self.geminiTelemetrySourceBookmarkData = geminiTelemetrySourceBookmarkData
        self.geminiDailyRequestCap = geminiDailyRequestCap
        self.codexManual = codexManual
        self.globalNotificationsEnabled = globalNotificationsEnabled
        self.macOSNotificationsEnabled = macOSNotificationsEnabled
        self.telegramNotificationsEnabled = telegramNotificationsEnabled
        self.discordNotificationsEnabled = discordNotificationsEnabled
        self.notificationPermissionStatus = notificationPermissionStatus
        self.telegram = telegram
        self.discord = discord
        self.localization = localization
        self.alertRules = alertRules
        self.deepSeekBalance = deepSeekBalance
        self.xAI = xAI
        self.kiro = kiro
        self.openCode = openCode
        self.experimentalUsage = experimentalUsage
        self.showMockDataWhenDisconnected = showMockDataWhenDisconnected
        self.launchAtLogin = launchAtLogin
        self.refreshIntervalSeconds = refreshIntervalSeconds
        self.menuBarHotkeyEnabled = menuBarHotkeyEnabled
        self.menuBarHotkeyPreset = menuBarHotkeyPreset
        self.weeklyDigestEnabled = weeklyDigestEnabled
        self.dailyDigestEnabled = dailyDigestEnabled
        self.weeklyDigestHour = min(max(weeklyDigestHour, 0), 23)
        self.weeklyDigestMinute = min(max(weeklyDigestMinute, 0), 59)
        self.dailyDigestHour = min(max(dailyDigestHour, 0), 23)
        self.dailyDigestMinute = min(max(dailyDigestMinute, 0), 59)
        self.weekStartDay = weekStartDay
        self.budget = budget
        self.displayCurrency = displayCurrency
        self.alertsSnoozedUntil = alertsSnoozedUntil
    }

    public func isAlertsSnoozed(at now: Date = Date()) -> Bool {
        alertsSnoozedUntil.map { $0 > now } ?? false
    }
    public mutating func normalizeMenuBarComposition() {
        if let primary = menuBarDisplayTarget, !isProviderEnabled(primary) {
            menuBarDisplayTarget = nil
        }

        let hasValidSecondary = menuBarSecondaryDisplayTarget.map {
            isProviderEnabled($0) && $0 != menuBarDisplayTarget
        } ?? false
        if !hasValidSecondary {
            menuBarSecondaryDisplayTarget = nil
            menuBarShowsSecondaryProvider = false
        }

        // The menu bar selection is intent, not state: keep a switched-off provider in the set so
        // switching it back on restores it. `effectiveMenuBarMetricProviders` intersects with the
        // enabled set at read time, so nothing disabled is ever drawn. Pruning here made the loss
        // permanent — a provider toggled off and on again was simply gone from the menu bar, with
        // nothing on screen to explain why.
        let enabledProviders = Set(self.enabledProviders)
        if menuBarMetricProviders.intersection(enabledProviders).isEmpty,
           let fallback = Provider.allCases.first(where: { enabledProviders.contains($0) }) {
            menuBarMetricProviders.insert(fallback)
        }
    }


    public var effectiveMenuBarMetricProviders: [Provider] {
        let enabledProviders = Set(self.enabledProviders)
        var providers = Provider.allCases.filter {
            enabledProviders.contains($0) && menuBarMetricProviders.contains($0)
        }

        if providers.isEmpty,
           let fallback = Provider.allCases.first(where: { enabledProviders.contains($0) }) {
            providers = [fallback]
        }

        if let target = menuBarDisplayTarget,
           let targetIndex = providers.firstIndex(of: target) {
            providers.remove(at: targetIndex)
            providers.insert(target, at: 0)
        }

        return providers
    }

    private enum CodingKeys: String, CodingKey {
        case claudeEnabled
        case codexEnabled
        case geminiEnabled
        case deepseekEnabled
        case xaiEnabled
        case opencodeEnabled
        case kiroEnabled
        case jetbrainsEnabled
        case minimaxEnabled
        case zaiEnabled
        case openrouterEnabled
        case commandcodeEnabled
        case deepseekAPIKeyConfigured
        case monitoredProviders
        case menuBarDisplayTarget
        case menuBarProviderGrouping
        case menuBarMetricProviders
        case menuBarDisplayStyle
        case menuBarPrimaryMetric
        case menuBarSecondaryDisplayTarget
        case menuBarShowsSecondaryProvider
        case menuBarTrendStyle
        case menuBarWidthLimit
        case capacityPercentDisplay
        case claudeStatusFilePath
        case claudeStatusFileBookmarkData
        case geminiTelemetryLogPath
        case geminiTelemetrySourceBookmarkData
        case geminiDailyRequestCap
        case codexManual
        case globalNotificationsEnabled
        case macOSNotificationsEnabled
        case telegramNotificationsEnabled
        case discordNotificationsEnabled
        case notificationPermissionStatus
        case telegram
        case discord
        case localization
        case alertRules
        case deepSeekBalance
        case xAI
        case kiro
        case openCode
        case experimentalUsage
        case showMockDataWhenDisconnected
        case launchAtLogin
        case refreshIntervalSeconds
        case menuBarHotkeyEnabled
        case menuBarHotkeyPreset
        case weeklyDigestEnabled
        case dailyDigestEnabled
        case weeklyDigestHour
        case weeklyDigestMinute
        case dailyDigestHour
        case dailyDigestMinute
        case weekStartDay
        case budget
        case displayCurrency
        case alertsSnoozedUntil
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            claudeEnabled: try container.decodeIfPresent(Bool.self, forKey: .claudeEnabled) ?? true,
            codexEnabled: try container.decodeIfPresent(Bool.self, forKey: .codexEnabled) ?? true,
            geminiEnabled: try container.decodeIfPresent(Bool.self, forKey: .geminiEnabled) ?? true,
            deepseekEnabled: try container.decodeIfPresent(Bool.self, forKey: .deepseekEnabled) ?? true,
            xaiEnabled: try container.decodeIfPresent(Bool.self, forKey: .xaiEnabled) ?? false,
            opencodeEnabled: try container.decodeIfPresent(Bool.self, forKey: .opencodeEnabled) ?? true,
            kiroEnabled: try container.decodeIfPresent(Bool.self, forKey: .kiroEnabled) ?? true,
            // These flags were added after the original decode list and were never read back, so
            // enabling one of these providers survived until the next launch and then silently
            // turned itself off: `enabledProviders` intersects the legacy flags with the monitored
            // set, and a flag that always decoded to false removed the provider again.
            jetbrainsEnabled: try container.decodeIfPresent(Bool.self, forKey: .jetbrainsEnabled) ?? false,
            minimaxEnabled: try container.decodeIfPresent(Bool.self, forKey: .minimaxEnabled) ?? false,
            zaiEnabled: try container.decodeIfPresent(Bool.self, forKey: .zaiEnabled) ?? false,
            openrouterEnabled: try container.decodeIfPresent(Bool.self, forKey: .openrouterEnabled) ?? false,
            commandcodeEnabled: try container.decodeIfPresent(Bool.self, forKey: .commandcodeEnabled) ?? false,
            deepseekAPIKeyConfigured: try container.decodeIfPresent(Bool.self, forKey: .deepseekAPIKeyConfigured) ?? false,
            claudeStatusFilePath: try container.decodeIfPresent(String.self, forKey: .claudeStatusFilePath) ?? "~/Library/Application Support/TokenPilot/claude-statusline.json",
            claudeStatusFileBookmarkData: try container.decodeIfPresent(Data.self, forKey: .claudeStatusFileBookmarkData),
            geminiTelemetryLogPath: try container.decodeIfPresent(String.self, forKey: .geminiTelemetryLogPath) ?? AppSettings.defaultAntigravityStatuslinePath,
            geminiTelemetrySourceBookmarkData: try container.decodeIfPresent(Data.self, forKey: .geminiTelemetrySourceBookmarkData),
            geminiDailyRequestCap: try container.decodeIfPresent(Int.self, forKey: .geminiDailyRequestCap) ?? 1000,
            codexManual: try container.decodeIfPresent(CodexManualSettings.self, forKey: .codexManual) ?? CodexManualSettings(),
            globalNotificationsEnabled: try container.decodeIfPresent(Bool.self, forKey: .globalNotificationsEnabled) ?? true,
            macOSNotificationsEnabled: try container.decodeIfPresent(Bool.self, forKey: .macOSNotificationsEnabled) ?? true,
            telegramNotificationsEnabled: try container.decodeIfPresent(Bool.self, forKey: .telegramNotificationsEnabled) ?? false,
            discordNotificationsEnabled: try container.decodeIfPresent(Bool.self, forKey: .discordNotificationsEnabled) ?? false,
            notificationPermissionStatus: try container.decodeIfPresent(NotificationPermissionState.self, forKey: .notificationPermissionStatus) ?? .notRequested,
            telegram: try container.decodeIfPresent(TelegramSettings.self, forKey: .telegram) ?? TelegramSettings(),
            discord: try container.decodeIfPresent(DiscordSettings.self, forKey: .discord) ?? DiscordSettings(),
            localization: try container.decodeIfPresent(LocalizationSettings.self, forKey: .localization) ?? LocalizationSettings(),
            alertRules: try container.decodeIfPresent([AlertRule].self, forKey: .alertRules) ?? AppSettings.defaultAlertRules,
            deepSeekBalance: try container.decodeIfPresent(DeepSeekBalanceSettings.self, forKey: .deepSeekBalance) ?? DeepSeekBalanceSettings(),
            xAI: try container.decodeIfPresent(XAISettings.self, forKey: .xAI) ?? XAISettings(),
            kiro: try container.decodeIfPresent(KiroSettings.self, forKey: .kiro) ?? KiroSettings(),
            openCode: try container.decodeIfPresent(OpenCodeSettings.self, forKey: .openCode) ?? OpenCodeSettings(),
            // Encoded but never decoded, so every relaunch silently withdrew a consent the user had
            // given: the experimental probes went quiet with no message and no way to tell why.
            // Reading it back means an explicit opt-in survives a restart; it is still opt-in only,
            // and `ExperimentalUsageSettings.init` still drops any version that is not the current one.
            experimentalUsage: try container.decodeIfPresent(ExperimentalUsageSettings.self, forKey: .experimentalUsage) ?? ExperimentalUsageSettings(),
            showMockDataWhenDisconnected: try container.decodeIfPresent(Bool.self, forKey: .showMockDataWhenDisconnected) ?? false,
            monitoredProviders: try container.decodeIfPresent(MonitoredProviderSettings.self, forKey: .monitoredProviders) ?? MonitoredProviderSettings(),
            menuBarDisplayTarget: Self.decodeProviderIfPresent(from: container, forKey: .menuBarDisplayTarget),
            menuBarProviderGrouping: Self.decodeMenuBarProviderGrouping(from: container),
            menuBarMetricProviders: Self.decodeMenuBarMetricProviders(from: container),
            menuBarDisplayStyle: Self.decodeMenuBarDisplayStyle(from: container),
            menuBarPrimaryMetric: Self.decodeMenuBarPrimaryMetric(from: container),
            menuBarSecondaryDisplayTarget: Self.decodeProviderIfPresent(from: container, forKey: .menuBarSecondaryDisplayTarget),
            menuBarShowsSecondaryProvider: try container.decodeIfPresent(Bool.self, forKey: .menuBarShowsSecondaryProvider) ?? false,
            menuBarTrendStyle: Self.decodeChoice(from: container, forKey: .menuBarTrendStyle, default: .sparkline),
            menuBarWidthLimit: Self.decodeChoice(from: container, forKey: .menuBarWidthLimit, default: .standard),
            capacityPercentDisplay: Self.decodeChoice(from: container, forKey: .capacityPercentDisplay, default: .remaining),
            launchAtLogin: try container.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false,
            refreshIntervalSeconds: try container.decodeIfPresent(Int.self, forKey: .refreshIntervalSeconds) ?? 60,
            menuBarHotkeyEnabled: try container.decodeIfPresent(Bool.self, forKey: .menuBarHotkeyEnabled) ?? false,
            menuBarHotkeyPreset: Self.decodeChoice(from: container, forKey: .menuBarHotkeyPreset, default: .cmdShiftSpace),
            weeklyDigestEnabled: try container.decodeIfPresent(Bool.self, forKey: .weeklyDigestEnabled) ?? false,
            dailyDigestEnabled: try container.decodeIfPresent(Bool.self, forKey: .dailyDigestEnabled) ?? false,
            weeklyDigestHour: try container.decodeIfPresent(Int.self, forKey: .weeklyDigestHour) ?? 9,
            weeklyDigestMinute: try container.decodeIfPresent(Int.self, forKey: .weeklyDigestMinute) ?? 0,
            dailyDigestHour: try container.decodeIfPresent(Int.self, forKey: .dailyDigestHour) ?? 18,
            dailyDigestMinute: try container.decodeIfPresent(Int.self, forKey: .dailyDigestMinute) ?? 0,
            weekStartDay: Self.decodeWeekStartDay(from: container),
            budget: try container.decodeIfPresent(BudgetGuardrailSettings.self, forKey: .budget) ?? BudgetGuardrailSettings(),
            displayCurrency: Self.decodeChoice(from: container, forKey: .displayCurrency, default: .usd),
            alertsSnoozedUntil: try container.decodeIfPresent(Date.self, forKey: .alertsSnoozedUntil)
        )
        self.normalizeMenuBarComposition()
    }

    /// Reads a string-backed choice without letting an unrecognised value fail the whole
    /// decode. A settings file written by a newer build would otherwise take every other
    /// preference down with it — providers, alert rules, digest schedule — over one word.
    private static func decodeChoice<Choice: RawRepresentable>(
        from container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys,
        default fallback: Choice
    ) -> Choice where Choice.RawValue == String {
        guard let rawValue = try? container.decodeIfPresent(String.self, forKey: key) else { return fallback }
        return Choice(rawValue: rawValue) ?? fallback
    }

    private static func decodeProviderIfPresent(from container: KeyedDecodingContainer<CodingKeys>, forKey key: CodingKeys) -> Provider? {
        guard let rawValue = try? container.decodeIfPresent(String.self, forKey: key) else { return nil }
        return Provider(rawValue: rawValue)
    }
    private static func decodeMenuBarDisplayStyle(from container: KeyedDecodingContainer<CodingKeys>) -> MenuBarDisplayStyle {
        guard let rawValue = try? container.decodeIfPresent(String.self, forKey: .menuBarDisplayStyle) else {
            return .detailed
        }
        return MenuBarDisplayStyle(rawValue: rawValue) ?? .detailed
    }
    private static func decodeMenuBarProviderGrouping(from container: KeyedDecodingContainer<CodingKeys>) -> MenuBarProviderGrouping {
        guard let rawValue = try? container.decodeIfPresent(String.self, forKey: .menuBarProviderGrouping) else {
            return .separate
        }
        return MenuBarProviderGrouping(rawValue: rawValue) ?? .separate
    }

    private static func decodeMenuBarMetricProviders(from container: KeyedDecodingContainer<CodingKeys>) -> Set<Provider> {
        guard let rawValues = try? container.decodeIfPresent([String].self, forKey: .menuBarMetricProviders) else {
            return Set(Provider.allCases)
        }
        return Set(rawValues.compactMap(Provider.init(rawValue:)))
    }

    private static func decodeMenuBarPrimaryMetric(from container: KeyedDecodingContainer<CodingKeys>) -> MenuBarPrimaryMetric {
        guard let rawValue = try? container.decodeIfPresent(String.self, forKey: .menuBarPrimaryMetric) else {
            return .remainingPercent
        }
        return MenuBarPrimaryMetric(rawValue: rawValue) ?? .remainingPercent
    }

    private static func decodeWeekStartDay(from container: KeyedDecodingContainer<CodingKeys>) -> WeekStartDay {
        guard let rawValue = try? container.decodeIfPresent(Int.self, forKey: .weekStartDay),
              let day = WeekStartDay(rawValue: rawValue) else {
            return .monday
        }
        return day
    }

    public static var defaultAlertRules: [AlertRule] {
        [
            AlertRule(provider: .claude, window: .fiveHour),
            AlertRule(provider: .claude, window: .weekly),
            AlertRule(provider: .codex, window: .fiveHour),
            AlertRule(provider: .codex, window: .weekly),
            AlertRule(provider: .gemini, window: .dailyRequests)
        ]
    }
}

/// Optional local token budgets for the day, week, and month windows.
///
/// These are local-activity budgets, never provider quota: a budget of 0 is
/// disabled, and reaching a budget does not change what the provider reports.
public struct BudgetGuardrailSettings: Codable, Equatable, Sendable {
    public var dailyTokens: Int
    public var weeklyTokens: Int
    public var monthlyTokens: Int
    /// Threshold percent (1...100) at which a budget-crossing macOS notification fires.
    public var alertThresholdPercent: Int

    public init(
        dailyTokens: Int = 0,
        weeklyTokens: Int = 0,
        monthlyTokens: Int = 0,
        alertThresholdPercent: Int = 80
    ) {
        self.dailyTokens = max(dailyTokens, 0)
        self.weeklyTokens = max(weeklyTokens, 0)
        self.monthlyTokens = max(monthlyTokens, 0)
        self.alertThresholdPercent = min(max(alertThresholdPercent, 1), 100)
    }

    public var hasAnyBudget: Bool {
        dailyTokens > 0 || weeklyTokens > 0 || monthlyTokens > 0
    }
}

// Provider helpers extracted to AppSettings+Providers.swift

public struct UsageMetrics: Codable, Equatable, Sendable {
    public var totalTokens: Int
    public var inputTokens: Int
    public var outputTokens: Int
    public var cacheTokens: Int
    public var requestCount: Int
    public var estimatedCostUSD: Decimal
    public var mostUsedProvider: Provider?
    public var busiestHour: Int?

    public init(
        totalTokens: Int = 0,
        inputTokens: Int = 0,
        outputTokens: Int = 0,
        cacheTokens: Int = 0,
        requestCount: Int = 0,
        estimatedCostUSD: Decimal = 0,
        mostUsedProvider: Provider? = nil,
        busiestHour: Int? = nil
    ) {
        self.totalTokens = totalTokens
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.cacheTokens = cacheTokens
        self.requestCount = requestCount
        self.estimatedCostUSD = estimatedCostUSD
        self.mostUsedProvider = mostUsedProvider
        self.busiestHour = busiestHour
    }
}

public enum HistoryPeriod: String, Codable, CaseIterable, Identifiable, Sendable {
    case today
    case last7Days
    case thisMonth

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .today: return "Today"
        case .last7Days: return "Last 7 days"
        case .thisMonth: return "This month"
        }
    }

    /// Where the period begins, the same bounds `AggregationService` filters by.
    public func start(now: Date, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        switch self {
        case .today: return today
        case .last7Days: return calendar.date(byAdding: .day, value: -6, to: today) ?? today
        case .thisMonth: return calendar.dateInterval(of: .month, for: now)?.start ?? today
        }
    }
}

public struct ProviderShare: Codable, Equatable, Identifiable, Sendable {
    public var id: Provider { provider }
    public var provider: Provider
    public var tokens: Int
    public var percent: Int
    public var requestCount: Int
    public var estimatedCostUSD: Decimal?

    public init(provider: Provider, tokens: Int, percent: Int, requestCount: Int = 0, estimatedCostUSD: Decimal? = nil) {
        self.provider = provider
        self.tokens = max(tokens, 0)
        self.percent = min(max(percent, 0), 100)
        self.requestCount = max(requestCount, 0)
        self.estimatedCostUSD = estimatedCostUSD
    }
}

public struct DailyUsageBar: Codable, Equatable, Identifiable, Sendable {
    public var id: String { dayLabel }
    public var dayLabel: String
    public var tokens: Int

    public init(dayLabel: String, tokens: Int) {
        self.dayLabel = dayLabel
        self.tokens = max(tokens, 0)
    }
}

/// One day cell in the History contribution heatmap. `level` is a 0...4 bucket derived from the
/// day's token share so the UI can map it to a neutral intensity scale (GitHub-style heatmap).
public struct UsageHeatCell: Codable, Equatable, Identifiable, Sendable {
    public var id: String { dateKey }
    public var dateKey: String
    public var tokens: Int
    public var level: Int

    public init(dateKey: String, tokens: Int, level: Int) {
        self.dateKey = dateKey
        self.tokens = max(tokens, 0)
        self.level = min(max(level, 0), 4)
    }
}

public struct AggregatedUsage: Codable, Equatable, Sendable {
    public var period: HistoryPeriod
    public var metrics: UsageMetrics
    public var sevenDayBars: [DailyUsageBar]
    public var providerShare: [ProviderShare]
    public var events: [UsageEvent]
    public var modelBreakdown: [ModelUsageShare]
    public var projectBreakdown: [ProjectUsageShare]

    public init(
        period: HistoryPeriod,
        metrics: UsageMetrics = UsageMetrics(),
        sevenDayBars: [DailyUsageBar] = [],
        providerShare: [ProviderShare] = [],
        events: [UsageEvent] = [],
        modelBreakdown: [ModelUsageShare] = [],
        projectBreakdown: [ProjectUsageShare] = []
    ) {
        self.period = period
        self.metrics = metrics
        self.sevenDayBars = sevenDayBars
        self.providerShare = providerShare
        self.events = events
        self.modelBreakdown = modelBreakdown
        self.projectBreakdown = projectBreakdown
    }
}

/// Per-model rollup for the selected history period, ranked so the heaviest consumer is first.
public struct ModelUsageShare: Codable, Equatable, Identifiable, Sendable {
    public var id: String { "\(provider.rawValue)|\(model)" }
    public var provider: Provider
    public var model: String
    public var tokens: Int
    public var requestCount: Int
    public var estimatedCostUSD: Decimal?
    public var tokenPercent: Int

    public init(
        provider: Provider,
        model: String,
        tokens: Int,
        requestCount: Int,
        estimatedCostUSD: Decimal?,
        tokenPercent: Int
    ) {
        self.provider = provider
        self.model = model
        self.tokens = max(tokens, 0)
        self.requestCount = max(requestCount, 0)
        self.estimatedCostUSD = estimatedCostUSD
        self.tokenPercent = min(max(tokenPercent, 0), 100)
    }
}

/// Per-project rollup for the selected history period, ranked so the heaviest consumer is first.
/// Today only opencode events carry a `projectLabel` (workspace folder name), so this surface is
/// opencode-local activity and is never part of export payloads.
public struct ProjectUsageShare: Codable, Equatable, Identifiable, Sendable {
    public var id: String { "\(provider.rawValue)|\(label)" }
    public var provider: Provider
    public var label: String
    public var tokens: Int
    public var requestCount: Int
    public var estimatedCostUSD: Decimal?
    public var tokenPercent: Int

    public init(
        provider: Provider,
        label: String,
        tokens: Int,
        requestCount: Int,
        estimatedCostUSD: Decimal?,
        tokenPercent: Int
    ) {
        self.provider = provider
        self.label = label
        self.tokens = max(tokens, 0)
        self.requestCount = max(requestCount, 0)
        self.estimatedCostUSD = estimatedCostUSD
        self.tokenPercent = min(max(tokenPercent, 0), 100)
    }
}
public enum CapacitySeriesKind: String, Codable, CaseIterable, Sendable {
    case fixedReset
    case rolling
    case calendarCap
    case balance
    case context
}

public enum CapacityUnit: String, Codable, CaseIterable, Sendable {
    case percent
    case currency
    case requestCount
    case tokens
    case credits
}

public enum CapacityContractError: Error, Equatable, Sendable {
    case invalidSeriesID
    case unsupportedSeries
    case invalidValue
    case invalidReset
    case futureObservation
    case expiredObservation
    case invalidCondition
    case invalidRule
    case invalidDeliveryKey
    case invalidDeliveryState
}

private enum CapacityValidation {
    static func isValidWindowID(_ value: String) -> Bool {
        guard (1...64).contains(value.utf8.count) else { return false }
        return value.unicodeScalars.allSatisfy { scalar in
            switch scalar.value {
            case 48...57, 97...122:
                return true
            case 45, 46, 95:
                return true
            default:
                return false
            }
        }
    }

    static func isValidCurrencyCode(_ value: String) -> Bool {
        guard value.utf8.count == 3 else { return false }
        return value.unicodeScalars.allSatisfy { scalar in
            (65...90).contains(scalar.value)
        }
    }
}

public struct CapacitySeriesID: Codable, Equatable, Hashable, Sendable, CustomStringConvertible {
    public let provider: Provider
    public let providerWindowID: String
    public let kind: CapacitySeriesKind
    public let unit: CapacityUnit
    public let durationMinutes: Int?

    private enum DurationSemantics: Sendable {
        case none
        case optionalExact(Int)
        case requiredPositive

        func supports(_ durationMinutes: Int?) -> Bool {
            switch self {
            case .none:
                return durationMinutes == nil
            case .optionalExact(let exact):
                return durationMinutes == nil || durationMinutes == exact
            case .requiredPositive:
                guard let durationMinutes else { return false }
                return durationMinutes > 0
            }
        }
    }

    private struct SeriesSemantics: Sendable {
        var providers: Set<Provider>
        var providerWindowID: String
        var kind: CapacitySeriesKind
        var unit: CapacityUnit
        var duration: DurationSemantics
        var resetCapable: Bool

        func matches(provider: Provider, providerWindowID: String, kind: CapacitySeriesKind, unit: CapacityUnit, durationMinutes: Int?) -> Bool {
            providers.contains(provider) &&
                self.providerWindowID == providerWindowID &&
                self.kind == kind &&
                self.unit == unit &&
                duration.supports(durationMinutes)
        }
    }

    private static let supportedSemantics: [SeriesSemantics] = [
        SeriesSemantics(providers: [.claude], providerWindowID: "five-hour", kind: .fixedReset, unit: .percent, duration: .optionalExact(300), resetCapable: true),
        SeriesSemantics(providers: [.claude], providerWindowID: "seven-day", kind: .fixedReset, unit: .percent, duration: .optionalExact(10_080), resetCapable: true),
        SeriesSemantics(providers: [.codex], providerWindowID: "rolling", kind: .rolling, unit: .percent, duration: .requiredPositive, resetCapable: true),
        SeriesSemantics(providers: [.gemini], providerWindowID: "daily-requests", kind: .calendarCap, unit: .requestCount, duration: .optionalExact(1_440), resetCapable: true),
        SeriesSemantics(providers: [.deepseek], providerWindowID: "balance", kind: .balance, unit: .currency, duration: .none, resetCapable: false),
        SeriesSemantics(providers: [.opencode, .commandcode], providerWindowID: "session-cost", kind: .balance, unit: .currency, duration: .none, resetCapable: false),
        SeriesSemantics(providers: [.opencode], providerWindowID: "opencode-go-rolling", kind: .fixedReset, unit: .percent, duration: .optionalExact(300), resetCapable: true),
        SeriesSemantics(providers: [.opencode], providerWindowID: "rate-limit", kind: .fixedReset, unit: .percent, duration: .none, resetCapable: true),
        SeriesSemantics(providers: [.opencode], providerWindowID: "opencode-go-monthly", kind: .fixedReset, unit: .percent, duration: .optionalExact(43_200), resetCapable: true),
        SeriesSemantics(providers: [.kiro], providerWindowID: "credits-used", kind: .balance, unit: .credits, duration: .none, resetCapable: false),
        SeriesSemantics(providers: [.kiro], providerWindowID: "usage-limits", kind: .fixedReset, unit: .percent, duration: .none, resetCapable: true),
        SeriesSemantics(providers: [.kiro], providerWindowID: "context-percent", kind: .context, unit: .percent, duration: .none, resetCapable: false),
        SeriesSemantics(providers: [.jetbrains], providerWindowID: "jetbrains-quota", kind: .fixedReset, unit: .percent, duration: .none, resetCapable: true),
        SeriesSemantics(providers: [.minimax], providerWindowID: "minimax-token-plan", kind: .fixedReset, unit: .percent, duration: .none, resetCapable: true),
        SeriesSemantics(providers: [.zai], providerWindowID: "zai-tokens-limit", kind: .fixedReset, unit: .percent, duration: .none, resetCapable: true),
        SeriesSemantics(providers: [.openrouter], providerWindowID: "openrouter-credits", kind: .fixedReset, unit: .percent, duration: .none, resetCapable: true),
        SeriesSemantics(providers: Set(Provider.allCases), providerWindowID: "context", kind: .context, unit: .tokens, duration: .none, resetCapable: false)
    ]

    public init(provider: Provider, providerWindowID: String, kind: CapacitySeriesKind, unit: CapacityUnit, durationMinutes: Int? = nil) throws {
        guard CapacityValidation.isValidWindowID(providerWindowID),
              durationMinutes == nil || durationMinutes! > 0 else {
            throw CapacityContractError.invalidSeriesID
        }
        guard Self.semantics(provider: provider, providerWindowID: providerWindowID, kind: kind, unit: unit, durationMinutes: durationMinutes) != nil else {
            throw CapacityContractError.unsupportedSeries
        }
        self.provider = provider
        self.providerWindowID = providerWindowID
        self.kind = kind
        self.unit = unit
        self.durationMinutes = durationMinutes
    }

    public var canonicalID: String {
        [provider.rawValue, providerWindowID, kind.rawValue, unit.rawValue, durationMinutes.map(String.init)].compactMap { $0 }.joined(separator: "/")
    }

    public var description: String { canonicalID }

    /// The window's length for clocks and projections: the reported one, or the one this contract
    /// fixes for the series when none was stored. Nil when neither is known.
    ///
    /// Read-only on purpose. Filling in `durationMinutes` instead would change `canonicalID`, and
    /// with it orphan the alert rules and history already saved under the old one.
    public var nominalDurationMinutes: Int? {
        if let durationMinutes { return durationMinutes }
        guard case .optionalExact(let exact) = Self.semantics(provider: provider, providerWindowID: providerWindowID, kind: kind, unit: unit, durationMinutes: nil)?.duration else { return nil }
        return exact
    }

    public var supportsReset: Bool {
        Self.semantics(provider: provider, providerWindowID: providerWindowID, kind: kind, unit: unit, durationMinutes: durationMinutes)?.resetCapable ?? false
    }

    private static func semantics(provider: Provider, providerWindowID: String, kind: CapacitySeriesKind, unit: CapacityUnit, durationMinutes: Int?) -> SeriesSemantics? {
        if provider == .codex,
           ["primary", "secondary", "rolling"].contains(providerWindowID),
           kind == .rolling,
           unit == .percent,
           durationMinutes.map({ $0 > 0 }) == true {
            return SeriesSemantics(providers: [.codex], providerWindowID: providerWindowID, kind: kind, unit: unit, duration: .requiredPositive, resetCapable: true)
        }
        return supportedSemantics.first {
            $0.matches(provider: provider, providerWindowID: providerWindowID, kind: kind, unit: unit, durationMinutes: durationMinutes)
        }
    }

    private enum CodingKeys: String, CodingKey {
        case provider
        case providerWindowID
        case kind
        case unit
        case durationMinutes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            provider: try container.decode(Provider.self, forKey: .provider),
            providerWindowID: try container.decode(String.self, forKey: .providerWindowID),
            kind: try container.decode(CapacitySeriesKind.self, forKey: .kind),
            unit: try container.decode(CapacityUnit.self, forKey: .unit),
            durationMinutes: try container.decodeIfPresent(Int.self, forKey: .durationMinutes)
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(provider, forKey: .provider)
        try container.encode(providerWindowID, forKey: .providerWindowID)
        try container.encode(kind, forKey: .kind)
        try container.encode(unit, forKey: .unit)
        try container.encodeIfPresent(durationMinutes, forKey: .durationMinutes)
    }
}

public struct CapacityValue: Codable, Equatable, Sendable {
    private enum Storage: Equatable, Sendable {
        case usedPercent(Int)
        case money(Decimal, currency: String)
        case count(Int)
        case tokens(Int)
        case credits(Decimal)
    }

    private let storage: Storage

    public init(usedPercent: Int) throws {
        guard (0...100).contains(usedPercent) else { throw CapacityContractError.invalidValue }
        self.storage = .usedPercent(usedPercent)
    }

    public init(money: Decimal, currency: String) throws {
        guard money >= 0, CapacityValidation.isValidCurrencyCode(currency) else {
            throw CapacityContractError.invalidValue
        }
        self.storage = .money(money, currency: currency)
    }

    public init(count: Int) throws {
        guard count >= 0 else { throw CapacityContractError.invalidValue }
        self.storage = .count(count)
    }

    public init(tokens: Int) throws {
        guard tokens >= 0 else { throw CapacityContractError.invalidValue }
        self.storage = .tokens(tokens)
    }

    public init(credits: Decimal) throws {
        guard credits >= 0 else { throw CapacityContractError.invalidValue }
        self.storage = .credits(credits)
    }

    public var kind: CapacityUnit {
        switch storage {
        case .usedPercent: .percent
        case .money: .currency
        case .count: .requestCount
        case .tokens: .tokens
        case .credits: .credits
        }
    }

    public var usedPercent: Int? {
        guard case let .usedPercent(value) = storage else { return nil }
        return value
    }

    public var moneyAmount: Decimal? {
        guard case let .money(amount, _) = storage else { return nil }
        return amount
    }

    public var currency: String? {
        guard case let .money(_, currency) = storage else { return nil }
        return currency
    }

    public var count: Int? {
        guard case let .count(value) = storage else { return nil }
        return value
    }

    public var tokens: Int? {
        guard case let .tokens(value) = storage else { return nil }
        return value
    }

    public var credits: Decimal? {
        guard case let .credits(value) = storage else { return nil }
        return value
    }

    public func validate() throws {
        switch storage {
        case let .usedPercent(value):
            guard (0...100).contains(value) else { throw CapacityContractError.invalidValue }
        case let .money(amount, currency):
            guard amount >= 0, CapacityValidation.isValidCurrencyCode(currency) else { throw CapacityContractError.invalidValue }
        case let .count(value), let .tokens(value):
            guard value >= 0 else { throw CapacityContractError.invalidValue }
        case let .credits(value):
            guard value >= 0 else { throw CapacityContractError.invalidValue }
        }
    }

    private enum CodingKeys: String, CodingKey {
        case usedPercent
        case money
        case count
        case tokens
        case credits
    }

    private enum AssociatedValueKeys: String, CodingKey {
        case value = "_0"
        case currency
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard container.allKeys.count == 1, let key = container.allKeys.first else {
            throw CapacityContractError.invalidValue
        }

        switch key {
        case .usedPercent:
            let value = try Self.decodeAssociatedInt(from: container, forKey: .usedPercent)
            try self.init(usedPercent: value)
        case .money:
            let nested = try container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .money)
            try self.init(
                money: try nested.decode(Decimal.self, forKey: .value),
                currency: try nested.decode(String.self, forKey: .currency)
            )
        case .count:
            let value = try Self.decodeAssociatedInt(from: container, forKey: .count)
            try self.init(count: value)
        case .tokens:
            let value = try Self.decodeAssociatedInt(from: container, forKey: .tokens)
            try self.init(tokens: value)
        case .credits:
            if let direct = try? container.decode(Decimal.self, forKey: .credits) {
                try self.init(credits: direct)
            } else {
                let nested = try container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .credits)
                try self.init(credits: try nested.decode(Decimal.self, forKey: .value))
            }
        }
    }

    public func encode(to encoder: Encoder) throws {
        try validate()
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch storage {
        case let .usedPercent(value):
            var nested = container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .usedPercent)
            try nested.encode(value, forKey: .value)
        case let .money(amount, currency):
            var nested = container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .money)
            try nested.encode(amount, forKey: .value)
            try nested.encode(currency, forKey: .currency)
        case let .count(value):
            var nested = container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .count)
            try nested.encode(value, forKey: .value)
        case let .tokens(value):
            var nested = container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .tokens)
            try nested.encode(value, forKey: .value)
        case let .credits(value):
            var nested = container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .credits)
            try nested.encode(value, forKey: .value)
        }
    }

    private static func decodeAssociatedInt(from container: KeyedDecodingContainer<CodingKeys>, forKey key: CodingKeys) throws -> Int {
        if let direct = try? container.decode(Int.self, forKey: key) {
            return direct
        }
        let nested = try container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: key)
        return try nested.decode(Int.self, forKey: .value)
    }
}

public enum CapacityAuthority: String, Codable, CaseIterable, Sendable {
    case providerReported
    case localDerived
    case userEntered
    case synthetic
    case unavailable
}

public enum CapacityStability: String, Codable, CaseIterable, Sendable {
    case supported
    case compatibilityBridge
    case experimentalTransport
    case manual
    case unavailable
}

public enum CapacityConsent: String, Codable, CaseIterable, Sendable {
    case notRequired
    case granted
    case denied
    case unavailable
}

public enum CapacityComparability: String, Codable, CaseIterable, Sendable {
    case comparable
    case incomparable
    case unavailable
}

public struct CapacityFreshnessPolicy: Codable, Equatable, Sendable {
    public let maximumAge: TimeInterval

    public init(maximumAge: TimeInterval) {
        self.maximumAge = max(0, maximumAge)
    }

    private enum CodingKeys: String, CodingKey {
        case maximumAge
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let maximumAge = try container.decode(TimeInterval.self, forKey: .maximumAge)
        guard maximumAge.isFinite, maximumAge >= 0 else { throw CapacityContractError.invalidValue }
        self.maximumAge = maximumAge
    }

    public func encode(to encoder: Encoder) throws {
        guard maximumAge.isFinite, maximumAge >= 0 else { throw CapacityContractError.invalidValue }
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(maximumAge, forKey: .maximumAge)
    }
}

public struct CapacityObservation: Codable, Equatable, Sendable {
    public let seriesID: CapacitySeriesID
    public let observedAt: Date
    public let resetAt: Date?
    public let cycleID: String?
    public let value: CapacityValue
    public let authority: CapacityAuthority
    public let stability: CapacityStability
    public let consent: CapacityConsent
    public let freshnessPolicy: CapacityFreshnessPolicy
    public let comparability: CapacityComparability
    public let parserRevision: String

    public init(seriesID: CapacitySeriesID, observedAt: Date, resetAt: Date? = nil, value: CapacityValue, authority: CapacityAuthority, stability: CapacityStability, consent: CapacityConsent = .notRequired, freshnessPolicy: CapacityFreshnessPolicy, comparability: CapacityComparability, parserRevision: String, now: Date) throws {
        try self.init(seriesID: seriesID, observedAt: observedAt, resetAt: resetAt, cycleID: nil, value: value, authority: authority, stability: stability, consent: consent, freshnessPolicy: freshnessPolicy, comparability: comparability, parserRevision: parserRevision)
        try validateAdmission(now: now)
    }

    private init(seriesID: CapacitySeriesID, observedAt: Date, resetAt: Date?, cycleID decodedCycleID: String?, value: CapacityValue, authority: CapacityAuthority, stability: CapacityStability, consent: CapacityConsent, freshnessPolicy: CapacityFreshnessPolicy, comparability: CapacityComparability, parserRevision: String) throws {
        try value.validate()
        guard value.kind == seriesID.unit else { throw CapacityContractError.invalidValue }
        guard resetAt == nil || seriesID.supportsReset else { throw CapacityContractError.invalidReset }

        // A quota window resets on a second, not a fraction of one, and the cycle id derived just
        // below already says so — it truncates. The instant itself did not, so a boundary a provider
        // recomputes per request (`2026-08-24T00:00:00.865Z`, then `…00.705Z` ninety seconds later)
        // read as two different resets of one cycle, and every poll stored a new record for a window
        // that had not moved.
        let normalizedReset = resetAt.map { Date(timeIntervalSince1970: $0.timeIntervalSince1970.rounded(.down)) }

        let derivedCycleID = Self.cycleID(seriesID: seriesID, resetAt: normalizedReset)
        if let decodedCycleID {
            guard !decodedCycleID.isEmpty, decodedCycleID == derivedCycleID else { throw CapacityContractError.invalidReset }
        }
        guard !parserRevision.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw CapacityContractError.invalidValue
        }

        self.seriesID = seriesID
        self.observedAt = observedAt
        self.resetAt = normalizedReset
        self.cycleID = derivedCycleID
        self.value = value
        self.authority = authority
        self.stability = stability
        self.consent = consent
        self.freshnessPolicy = freshnessPolicy
        self.comparability = comparability
        self.parserRevision = parserRevision
    }

    public func validateAdmission(now: Date) throws {
        guard observedAt <= now.addingTimeInterval(60) else { throw CapacityContractError.futureObservation }
        guard observedAt >= now.addingTimeInterval(-45 * 24 * 60 * 60) else { throw CapacityContractError.expiredObservation }
    }

    private static func cycleID(seriesID: CapacitySeriesID, resetAt: Date?) -> String? {
        resetAt.map { "\(seriesID.canonicalID)/\(Int($0.timeIntervalSince1970))" }
    }

    private enum CodingKeys: String, CodingKey {
        case seriesID
        case observedAt
        case resetAt
        case cycleID
        case value
        case authority
        case stability
        case consent
        case freshnessPolicy
        case comparability
        case parserRevision
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            seriesID: try container.decode(CapacitySeriesID.self, forKey: .seriesID),
            observedAt: try container.decode(Date.self, forKey: .observedAt),
            resetAt: try container.decodeIfPresent(Date.self, forKey: .resetAt),
            cycleID: try container.decodeIfPresent(String.self, forKey: .cycleID),
            value: try container.decode(CapacityValue.self, forKey: .value),
            authority: try container.decode(CapacityAuthority.self, forKey: .authority),
            stability: try container.decode(CapacityStability.self, forKey: .stability),
            consent: try container.decodeIfPresent(CapacityConsent.self, forKey: .consent) ?? .notRequired,
            freshnessPolicy: try container.decode(CapacityFreshnessPolicy.self, forKey: .freshnessPolicy),
            comparability: try container.decode(CapacityComparability.self, forKey: .comparability),
            parserRevision: try container.decode(String.self, forKey: .parserRevision)
        )
    }

    public func encode(to encoder: Encoder) throws {
        try value.validate()
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(seriesID, forKey: .seriesID)
        try container.encode(observedAt, forKey: .observedAt)
        try container.encodeIfPresent(resetAt, forKey: .resetAt)
        try container.encodeIfPresent(cycleID, forKey: .cycleID)
        try container.encode(value, forKey: .value)
        try container.encode(authority, forKey: .authority)
        try container.encode(stability, forKey: .stability)
        try container.encode(consent, forKey: .consent)
        try container.encode(freshnessPolicy, forKey: .freshnessPolicy)
        try container.encode(comparability, forKey: .comparability)
        try container.encode(parserRevision, forKey: .parserRevision)
    }
}

public enum CapacityFreshness: String, Codable, Equatable, Sendable {
    case fresh
    case stale
    case unavailable
}

public enum CapacityEligibilityReason: String, Codable, Equatable, Sendable {
    case eligible
    case unsupportedSource
    case manualSource
    case staleEvidence
    case activityOnly
    case invalidEvidence
    case pendingBalanceBinding
}

public enum CapacityRisk: String, Codable, Equatable, Sendable {
    case normal
    case warning
    case critical
    case informational
    case stale
    case unavailable
}

public enum CapacityAlertEligibility: String, Codable, Equatable, Sendable {
    case percent
    case balance
    case ineligible
}

public enum CapacityForecastAvailability: String, Codable, Equatable, Sendable {
    case unavailableUnsupportedSource
    case unavailableEvidence
    case unavailableSource
    case unavailableUnit
    case cohortOnly
}

public enum CapacityActionKey: String, Codable, Equatable, Sendable {
    case waitForReset
    case refreshProvider
    case reviewSource
    case reviewExperimentalConnector
    case enterManualValue
    case reviewBalance
    case openProviderDiagnostics
}

public struct CapacityAssessment: Codable, Equatable, Sendable {
    public let observation: CapacityObservation
    public let freshness: CapacityFreshness
    public let eligibilityReason: CapacityEligibilityReason
    public let risk: CapacityRisk
    public let alertEligibility: CapacityAlertEligibility
    public let forecast: CapacityForecastAvailability
    public let actionKey: CapacityActionKey
    public let transitionKey: String
    public init(observation: CapacityObservation, freshness: CapacityFreshness, eligibilityReason: CapacityEligibilityReason, risk: CapacityRisk, alertEligibility: CapacityAlertEligibility, forecast: CapacityForecastAvailability, actionKey: CapacityActionKey, transitionKey: String) {
        self.observation = observation
        self.freshness = freshness
        self.eligibilityReason = eligibilityReason
        self.risk = risk
        self.alertEligibility = alertEligibility
        self.forecast = forecast
        self.actionKey = actionKey
        self.transitionKey = transitionKey
    }
}

public struct CapacityRuntimeControl: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let assessmentEnabled: Bool
    public init(schemaVersion: Int = 1, assessmentEnabled: Bool = true) {
        self.schemaVersion = schemaVersion
        self.assessmentEnabled = assessmentEnabled
    }
}

/// A point at which an alert fires: either a used-percentage, or the window resetting.
///
/// This was four fixed cases — reset, 50, 80, 100 — so a user who wanted warning at 90% could not
/// have one, which is a strange limitation in a tool whose entire job is warning you before you run
/// out. Any percentage now works.
///
/// The three original percentages keep their original spellings (`fifty`, `eighty`, `hundred`)
/// rather than becoming `p50`/`p80`/`p100`. Delivered-alert state is persisted by this raw value, so
/// renaming them would make every already-delivered alert look undelivered and fire a second time on
/// the first launch after updating.
public struct CapacityAlertPercentThreshold: Codable, Hashable, Sendable, Comparable {
    public let rawValue: String

    private init(unchecked rawValue: String) {
        self.rawValue = rawValue
    }

    /// The window rolled over. Not a percentage, so it sorts before all of them.
    public static let reset = CapacityAlertPercentThreshold(unchecked: "reset")
    public static let fifty = CapacityAlertPercentThreshold(unchecked: "fifty")
    public static let eighty = CapacityAlertPercentThreshold(unchecked: "eighty")
    public static let hundred = CapacityAlertPercentThreshold(unchecked: "hundred")

    /// The percentages that existed before thresholds were configurable, by their stored spelling.
    private static let legacySpellings: [Int: String] = [50: "fifty", 80: "eighty", 100: "hundred"]

    /// Alerting at 0% would fire on an untouched window; above 100 can never be reached.
    public static let validPercents = 1...100

    /// Returns nil rather than clamping: a threshold the user cannot reach is a promise the app
    /// cannot keep, and silently moving it to 100 would hide that.
    public static func percent(_ value: Int) -> CapacityAlertPercentThreshold? {
        guard validPercents.contains(value) else { return nil }
        return CapacityAlertPercentThreshold(unchecked: legacySpellings[value] ?? "p\(value)")
    }

    /// nil for ``reset``, which is an event rather than a level.
    public var percent: Int? {
        switch rawValue {
        case "reset": return nil
        case "fifty": return 50
        case "eighty": return 80
        case "hundred": return 100
        default:
            guard rawValue.hasPrefix("p"), let value = Int(rawValue.dropFirst()) else { return nil }
            return Self.validPercents.contains(value) ? value : nil
        }
    }

    public var isReset: Bool { rawValue == "reset" }

    /// Reset first, then ascending percentage — the order alerts should be evaluated in.
    public static func < (lhs: Self, rhs: Self) -> Bool {
        switch (lhs.percent, rhs.percent) {
        case let (left?, right?): return left < right
        case (nil, _?): return true
        case (_?, nil): return false
        default: return lhs.rawValue < rhs.rawValue
        }
    }

    public init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        let candidate = CapacityAlertPercentThreshold(unchecked: raw)
        guard candidate.isReset || candidate.percent != nil else {
            throw CapacityContractError.invalidCondition
        }
        self = candidate
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}

public enum CapacityAlertConditionKind: String, Codable, CaseIterable, Sendable {
    case percentThresholds
    case balanceBelow
    case pendingBalanceCurrencyBinding
}

public struct CapacityAlertCondition: Codable, Equatable, Sendable {
    private enum Storage: Equatable, Sendable {
        case percentThresholds(Set<CapacityAlertPercentThreshold>)
        case balanceBelow(threshold: Decimal, currency: String, rearmAtOrAboveThreshold: Bool)
        case pendingBalanceCurrencyBinding
    }

    private let storage: Storage

    public var kind: CapacityAlertConditionKind {
        switch storage {
        case .percentThresholds: .percentThresholds
        case .balanceBelow: .balanceBelow
        case .pendingBalanceCurrencyBinding: .pendingBalanceCurrencyBinding
        }
    }

    public var enabledPercentThresholds: Set<CapacityAlertPercentThreshold> {
        guard case let .percentThresholds(thresholds) = storage else { return [] }
        return thresholds
    }

    public var balanceThreshold: Decimal? {
        guard case let .balanceBelow(threshold, _, _) = storage else { return nil }
        return threshold
    }

    public var balanceCurrency: String? {
        guard case let .balanceBelow(_, currency, _) = storage else { return nil }
        return currency
    }

    public var rearmAtOrAboveThreshold: Bool? {
        guard case let .balanceBelow(_, _, rearmAtOrAboveThreshold) = storage else { return nil }
        return rearmAtOrAboveThreshold
    }

    private init(storage: Storage) {
        self.storage = storage
    }

    /// The three original percentages, kept because most callers and every stored rule speak in them.
    public static func percentThresholds(reset: Bool, fifty: Bool, eighty: Bool, hundred: Bool) -> CapacityAlertCondition {
        var thresholds: Set<CapacityAlertPercentThreshold> = []
        if reset { thresholds.insert(.reset) }
        if fifty { thresholds.insert(.fifty) }
        if eighty { thresholds.insert(.eighty) }
        if hundred { thresholds.insert(.hundred) }
        return CapacityAlertCondition(storage: .percentThresholds(thresholds))
    }

    /// Any set of percentages the user chose. Values outside 1...100 are dropped rather than
    /// clamped — a threshold that cannot be reached is a promise the app cannot keep.
    public static func percentThresholds(reset: Bool, percents: some Sequence<Int>) -> CapacityAlertCondition {
        var thresholds = Set(percents.compactMap(CapacityAlertPercentThreshold.percent))
        if reset { thresholds.insert(.reset) }
        return CapacityAlertCondition(storage: .percentThresholds(thresholds))
    }

    public static func percentThresholds(_ thresholds: Set<CapacityAlertPercentThreshold>) -> CapacityAlertCondition {
        CapacityAlertCondition(storage: .percentThresholds(thresholds))
    }

    public static func balanceBelow(threshold: Decimal, currency: String, rearmAtOrAboveThreshold: Bool) throws -> CapacityAlertCondition {
        guard threshold >= 0, CapacityValidation.isValidCurrencyCode(currency) else {
            throw CapacityContractError.invalidCondition
        }
        return CapacityAlertCondition(storage: .balanceBelow(threshold: threshold, currency: currency, rearmAtOrAboveThreshold: rearmAtOrAboveThreshold))
    }

    public static var pendingBalanceCurrencyBinding: CapacityAlertCondition {
        CapacityAlertCondition(storage: .pendingBalanceCurrencyBinding)
    }

    private static func decodeCanonicalDecimal(from container: KeyedDecodingContainer<AssociatedValueKeys>, forKey key: AssociatedValueKeys) throws -> Decimal {
        if let string = try? container.decode(String.self, forKey: key),
           let decimal = Decimal(string: string, locale: Locale(identifier: "en_US_POSIX")) {
            return decimal
        }
        return try container.decode(Decimal.self, forKey: key)
    }

    private enum CodingKeys: String, CodingKey {
        case percentThresholds
        case balanceBelow
        case pendingBalanceCurrencyBinding
    }

    private enum AssociatedValueKeys: String, CodingKey {
        case reset
        case fifty
        case eighty
        case hundred
        case percents
        case threshold
        case currency
        case rearmAtOrAboveThreshold
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard container.allKeys.count == 1, let key = container.allKeys.first else {
            throw CapacityContractError.invalidCondition
        }

        switch key {
        case .percentThresholds:
            let nested = try container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .percentThresholds)
            var thresholds: Set<CapacityAlertPercentThreshold> = []
            if try nested.decodeIfPresent(Bool.self, forKey: .reset) ?? false { thresholds.insert(.reset) }
            if try nested.decodeIfPresent(Bool.self, forKey: .fifty) ?? false { thresholds.insert(.fifty) }
            if try nested.decodeIfPresent(Bool.self, forKey: .eighty) ?? false { thresholds.insert(.eighty) }
            if try nested.decodeIfPresent(Bool.self, forKey: .hundred) ?? false { thresholds.insert(.hundred) }
            // A file written before thresholds were configurable has no `percents`, and the
            // booleans above already carry everything it could express.
            for percent in try nested.decodeIfPresent([Int].self, forKey: .percents) ?? [] {
                guard let threshold = CapacityAlertPercentThreshold.percent(percent) else {
                    throw CapacityContractError.invalidCondition
                }
                thresholds.insert(threshold)
            }
            self = .percentThresholds(thresholds)
        case .balanceBelow:
            let nested = try container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .balanceBelow)
            self = try .balanceBelow(
                threshold: try Self.decodeCanonicalDecimal(from: nested, forKey: .threshold),
                currency: try nested.decode(String.self, forKey: .currency),
                rearmAtOrAboveThreshold: try nested.decodeIfPresent(Bool.self, forKey: .rearmAtOrAboveThreshold) ?? true
            )
        case .pendingBalanceCurrencyBinding:
            let nested = try container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .pendingBalanceCurrencyBinding)
            guard nested.allKeys.isEmpty else { throw CapacityContractError.invalidCondition }
            self = .pendingBalanceCurrencyBinding
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch storage {
        case let .percentThresholds(thresholds):
            var nested = container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .percentThresholds)
            // The three original percentages keep their boolean keys so a build from before
            // thresholds were configurable still reads a file this one wrote, and `percents`
            // carries the full set for builds that understand it.
            try nested.encode(thresholds.contains(.reset), forKey: .reset)
            try nested.encode(thresholds.contains(.fifty), forKey: .fifty)
            try nested.encode(thresholds.contains(.eighty), forKey: .eighty)
            try nested.encode(thresholds.contains(.hundred), forKey: .hundred)
            let percents = thresholds.compactMap(\.percent).sorted()
            if !percents.isEmpty {
                try nested.encode(percents, forKey: .percents)
            }
        case let .balanceBelow(threshold, currency, rearmAtOrAboveThreshold):
            guard threshold >= 0, CapacityValidation.isValidCurrencyCode(currency) else {
                throw CapacityContractError.invalidCondition
            }
            var nested = container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .balanceBelow)
            try nested.encode(CapacityCanonical.thresholdCanonical(threshold), forKey: .threshold)
            try nested.encode(currency, forKey: .currency)
            try nested.encode(rearmAtOrAboveThreshold, forKey: .rearmAtOrAboveThreshold)
        case .pendingBalanceCurrencyBinding:
            _ = container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .pendingBalanceCurrencyBinding)
        }
    }
}

public struct CapacityAlertRouting: Codable, Equatable, Sendable {
    public var macOS: Bool
    public var telegram: Bool
    public var discord: Bool
    public init(macOS: Bool = true, telegram: Bool = false, discord: Bool = false) {
        self.macOS = macOS; self.telegram = telegram; self.discord = discord
    }
}

public enum CapacityAlertChannel: String, Codable, CaseIterable, Sendable { case macOS, telegram, discord }
public enum CapacityAlertDeliveryStatus: String, Codable, Equatable, Sendable { case idle, pending, delivered, failed }

public struct CapacityAlertDeliveryKey: Codable, Equatable, Hashable, Sendable, CustomStringConvertible {
    public let ruleID: String
    public let conditionRevision: Int
    public let channel: CapacityAlertChannel

    public var description: String {
        "\(ruleID)/revision-\(conditionRevision)/\(channel.rawValue)"
    }

    public init(ruleID: String, conditionRevision: Int, channel: CapacityAlertChannel) throws {
        guard ruleID == ruleID.trimmingCharacters(in: .whitespacesAndNewlines),
              !ruleID.isEmpty,
              conditionRevision > 0 else {
            throw CapacityContractError.invalidDeliveryKey
        }
        self.ruleID = ruleID
        self.conditionRevision = conditionRevision
        self.channel = channel
    }

    private enum CodingKeys: String, CodingKey {
        case ruleID
        case conditionRevision
        case channel
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            ruleID: try container.decode(String.self, forKey: .ruleID),
            conditionRevision: try container.decode(Int.self, forKey: .conditionRevision),
            channel: try container.decode(CapacityAlertChannel.self, forKey: .channel)
        )
    }

    public func encode(to encoder: Encoder) throws {
        guard conditionRevision > 0, !ruleID.isEmpty else { throw CapacityContractError.invalidDeliveryKey }
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(ruleID, forKey: .ruleID)
        try container.encode(conditionRevision, forKey: .conditionRevision)
        try container.encode(channel, forKey: .channel)
    }
}

public enum CapacityAlertConditionState: Codable, Equatable, Sendable {
    case percent(activeCycleID: String?, lastUsed: Int?, deliveredThresholds: Set<CapacityAlertPercentThreshold>)
    case balance(lastKnownBelow: Bool?, crossingGeneration: Int, deliveredCrossingGeneration: Int?)

    public var kind: CapacityAlertConditionKind {
        switch self {
        case .percent: .percentThresholds
        case .balance: .balanceBelow
        }
    }

    fileprivate func validate() throws {
        switch self {
        case let .percent(activeCycleID, lastUsed, _):
            guard activeCycleID?.isEmpty != true else { throw CapacityContractError.invalidDeliveryState }
            if let lastUsed {
                guard (0...100).contains(lastUsed) else { throw CapacityContractError.invalidDeliveryState }
            }
        case let .balance(_, crossingGeneration, deliveredCrossingGeneration):
            guard crossingGeneration >= 0 else { throw CapacityContractError.invalidDeliveryState }
            if let deliveredCrossingGeneration {
                guard deliveredCrossingGeneration >= 0,
                      deliveredCrossingGeneration <= crossingGeneration else {
                    throw CapacityContractError.invalidDeliveryState
                }
            }
        }
    }

    private enum CodingKeys: String, CodingKey {
        case percent
        case balance
    }

    private enum AssociatedValueKeys: String, CodingKey {
        case activeCycleID
        case lastUsed
        case deliveredThresholds
        case lastKnownBelow
        case crossingGeneration
        case deliveredCrossingGeneration
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard container.allKeys.count == 1, let key = container.allKeys.first else {
            throw CapacityContractError.invalidDeliveryState
        }

        switch key {
        case .percent:
            let nested = try container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .percent)
            self = .percent(
                activeCycleID: try nested.decodeIfPresent(String.self, forKey: .activeCycleID),
                lastUsed: try nested.decodeIfPresent(Int.self, forKey: .lastUsed),
                deliveredThresholds: try nested.decodeIfPresent(Set<CapacityAlertPercentThreshold>.self, forKey: .deliveredThresholds) ?? []
            )
        case .balance:
            let nested = try container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .balance)
            self = .balance(
                lastKnownBelow: try nested.decodeIfPresent(Bool.self, forKey: .lastKnownBelow),
                crossingGeneration: try nested.decode(Int.self, forKey: .crossingGeneration),
                deliveredCrossingGeneration: try nested.decodeIfPresent(Int.self, forKey: .deliveredCrossingGeneration)
            )
        }
        try validate()
    }

    public func encode(to encoder: Encoder) throws {
        try validate()
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case let .percent(activeCycleID, lastUsed, deliveredThresholds):
            var nested = container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .percent)
            try nested.encodeIfPresent(activeCycleID, forKey: .activeCycleID)
            try nested.encodeIfPresent(lastUsed, forKey: .lastUsed)
            try nested.encode(deliveredThresholds.sorted { $0.rawValue < $1.rawValue }, forKey: .deliveredThresholds)
        case let .balance(lastKnownBelow, crossingGeneration, deliveredCrossingGeneration):
            var nested = container.nestedContainer(keyedBy: AssociatedValueKeys.self, forKey: .balance)
            try nested.encodeIfPresent(lastKnownBelow, forKey: .lastKnownBelow)
            try nested.encode(crossingGeneration, forKey: .crossingGeneration)
            try nested.encodeIfPresent(deliveredCrossingGeneration, forKey: .deliveredCrossingGeneration)
        }
    }
}

public struct CapacityAlertDeliveryState: Codable, Equatable, Sendable {
    public var key: CapacityAlertDeliveryKey
    public var status: CapacityAlertDeliveryStatus
    public var lastAttemptAt: Date?
    public var lastSuccessAt: Date?
    public var conditionState: CapacityAlertConditionState

    public init(key: CapacityAlertDeliveryKey, status: CapacityAlertDeliveryStatus = .idle, lastAttemptAt: Date? = nil, lastSuccessAt: Date? = nil, conditionState: CapacityAlertConditionState) throws {
        try conditionState.validate()
        self.key = key
        self.status = status
        self.lastAttemptAt = lastAttemptAt
        self.lastSuccessAt = lastSuccessAt
        self.conditionState = conditionState
    }

    private enum CodingKeys: String, CodingKey {
        case key
        case status
        case lastAttemptAt
        case lastSuccessAt
        case conditionState
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            key: try container.decode(CapacityAlertDeliveryKey.self, forKey: .key),
            status: try container.decodeIfPresent(CapacityAlertDeliveryStatus.self, forKey: .status) ?? .idle,
            lastAttemptAt: try container.decodeIfPresent(Date.self, forKey: .lastAttemptAt),
            lastSuccessAt: try container.decodeIfPresent(Date.self, forKey: .lastSuccessAt),
            conditionState: try container.decode(CapacityAlertConditionState.self, forKey: .conditionState)
        )
    }

    public func encode(to encoder: Encoder) throws {
        try conditionState.validate()
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(key, forKey: .key)
        try container.encode(status, forKey: .status)
        try container.encodeIfPresent(lastAttemptAt, forKey: .lastAttemptAt)
        try container.encodeIfPresent(lastSuccessAt, forKey: .lastSuccessAt)
        try container.encode(conditionState, forKey: .conditionState)
    }
}

public struct CapacityAlertRule: Codable, Equatable, Sendable, Identifiable {
    public let provider: Provider
    public let seriesID: CapacitySeriesID
    public let authority: CapacityAuthority
    public let stability: CapacityStability
    public var enabled: Bool
    public var routing: CapacityAlertRouting
    public var conditionRevision: Int
    public var condition: CapacityAlertCondition
    public var id: String { [provider.rawValue, seriesID.canonicalID, condition.kind.rawValue, authority.rawValue, stability.rawValue].joined(separator: "/") }

    public init(provider: Provider, seriesID: CapacitySeriesID, authority: CapacityAuthority, stability: CapacityStability, enabled: Bool, routing: CapacityAlertRouting, conditionRevision: Int = 1, condition: CapacityAlertCondition) throws {
        guard conditionRevision > 0 else { throw CapacityContractError.invalidRule }
        try Self.validate(provider: provider, seriesID: seriesID, authority: authority, stability: stability, condition: condition)

        self.provider = provider
        self.seriesID = seriesID
        self.authority = authority
        self.stability = stability
        self.enabled = condition.kind == .pendingBalanceCurrencyBinding ? false : enabled
        self.routing = routing
        self.conditionRevision = conditionRevision
        self.condition = condition
    }

    public var isPendingBalanceBinding: Bool {
        condition.kind == .pendingBalanceCurrencyBinding
    }

    private static func validate(provider: Provider, seriesID: CapacitySeriesID, authority: CapacityAuthority, stability: CapacityStability, condition: CapacityAlertCondition) throws {
        guard provider == seriesID.provider else { throw CapacityContractError.invalidRule }
        guard authority == .providerReported, stability == .supported else { throw CapacityContractError.invalidRule }

        switch condition.kind {
        case .percentThresholds:
            guard seriesID.unit == .percent else { throw CapacityContractError.invalidRule }
            if condition.enabledPercentThresholds.contains(.reset) {
                guard seriesID.supportsReset else { throw CapacityContractError.invalidRule }
            }
        case .balanceBelow, .pendingBalanceCurrencyBinding:
            guard seriesID.kind == .balance, seriesID.unit == .currency else { throw CapacityContractError.invalidRule }
        }
    }

    private enum CodingKeys: String, CodingKey {
        case provider
        case seriesID
        case authority
        case stability
        case enabled
        case routing
        case conditionRevision
        case condition
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            provider: try container.decode(Provider.self, forKey: .provider),
            seriesID: try container.decode(CapacitySeriesID.self, forKey: .seriesID),
            authority: try container.decode(CapacityAuthority.self, forKey: .authority),
            stability: try container.decode(CapacityStability.self, forKey: .stability),
            enabled: try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? false,
            routing: try container.decodeIfPresent(CapacityAlertRouting.self, forKey: .routing) ?? CapacityAlertRouting(),
            conditionRevision: try container.decode(Int.self, forKey: .conditionRevision),
            condition: try container.decode(CapacityAlertCondition.self, forKey: .condition)
        )
    }

    public func encode(to encoder: Encoder) throws {
        try Self.validate(provider: provider, seriesID: seriesID, authority: authority, stability: stability, condition: condition)
        guard conditionRevision > 0 else { throw CapacityContractError.invalidRule }

        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(provider, forKey: .provider)
        try container.encode(seriesID, forKey: .seriesID)
        try container.encode(authority, forKey: .authority)
        try container.encode(stability, forKey: .stability)
        try container.encode(condition.kind == .pendingBalanceCurrencyBinding ? false : enabled, forKey: .enabled)
        try container.encode(routing, forKey: .routing)
        try container.encode(conditionRevision, forKey: .conditionRevision)
        try container.encode(condition, forKey: .condition)
    }
}

public extension CapacityAlertDeliveryKey {
    init(rule: CapacityAlertRule, channel: CapacityAlertChannel) {
        self.ruleID = rule.id
        self.conditionRevision = rule.conditionRevision
        self.channel = channel
    }
}

// MARK: - Experimental Grok OAuth weekly usage (transient, non-Codable)

public enum XAIProvenance: Sendable, Equatable {
    case standard
    case experimentalOAuthWeekly
}

/// Unforgeable provenance envelope. Experimental storage is module-internal only.
public struct XAIProvenancedSnapshot: @unchecked Sendable {
    internal let storage: ProviderSnapshot
    public let provenance: XAIProvenance

    public init(standard snapshot: ProviderSnapshot) {
        self.storage = snapshot
        self.provenance = .standard
    }

    internal init(
        experimentalOAuthWeekly snapshot: ProviderSnapshot,
        capability: XAIExperimentalProvenanceCapability
    ) {
        _ = capability
        self.storage = snapshot
        self.provenance = .experimentalOAuthWeekly
    }
}

public struct XAIProvenancedObservation: @unchecked Sendable {
    internal let storage: CapacityObservation
    public let provenance: XAIProvenance

    public init(standard observation: CapacityObservation) {
        self.storage = observation
        self.provenance = .standard
    }

    internal init(
        experimentalOAuthWeekly observation: CapacityObservation,
        capability: XAIExperimentalProvenanceCapability
    ) {
        _ = capability
        self.storage = observation
        self.provenance = .experimentalOAuthWeekly
    }
}

/// Capability token that only Core experimental construction owns.
internal struct XAIExperimentalProvenanceCapability: Sendable {
    fileprivate init() {}

    static let owned = XAIExperimentalProvenanceCapability()
}

public enum UsageRefreshIntent: Sendable, Equatable {
    case startup
    case automaticTimer
    case settingsChanged
    case manual
    case connectionCheck
}

public enum XAISelectedOutcome: Sendable, Equatable {
    case oauthWeekly
    case manualWeekly
    case localSignals
    case neutral
}

public enum XAIRefreshCompletion: Sendable, Equatable {
    case completed
    case cancelledOrdinarily
}

public enum XAIResultOrigin: Sendable, Equatable {
    case fresh
    case successCache
    case failureBackoff
    case manualCooldown
    case shutdownFallback
}

public enum XAIUnavailableReason: Error, Equatable, Sendable {
    case consentNotGranted
    case appSandboxed
    case settingsPersistenceFailed
    case descriptorNotFound
    case descriptorPermissionDenied
    case descriptorUnsafe
    case descriptorRace
    case descriptorTooLarge
    case descriptorMalformed
    case selectedScopeMissing
    case selectedScopeDuplicate
    case selectedFieldDuplicate
    case selectedFieldWrongType
    case selectedAuthContractMismatch
    case credentialExpired
    case billingHTTP401
    case billingHTTP403
    case billingHTTP429
    case billingHTTPOther
    case billingTimeout
    case billingNetwork
    case billingCancelled
    case billingResponseTooLarge
    case billingDTOInvalid
    case staleResult
}

public struct XAIRefreshTicket: Sendable, Equatable {
    fileprivate let generation: UInt64

    internal init(generation: UInt64) {
        self.generation = generation
    }
}

/// Transient presentation-only OAuth weekly result. Never Codable; barred from standard sinks.
public struct XAIRefreshResult: Sendable {
    public let selectedOutcome: XAISelectedOutcome
    public let selectedSnapshot: XAIProvenancedSnapshot
    public let oauthFailure: XAIUnavailableReason?
    public let statusKey: String
    public let actionKey: String
    public let fetchedAt: Date?
    public let resolvedAt: Date
    public let origin: XAIResultOrigin
    public let completion: XAIRefreshCompletion

    public init(
        selectedOutcome: XAISelectedOutcome,
        selectedSnapshot: XAIProvenancedSnapshot,
        oauthFailure: XAIUnavailableReason?,
        statusKey: String,
        actionKey: String,
        fetchedAt: Date?,
        resolvedAt: Date,
        origin: XAIResultOrigin,
        completion: XAIRefreshCompletion
    ) {
        self.selectedOutcome = selectedOutcome
        self.selectedSnapshot = selectedSnapshot
        self.oauthFailure = oauthFailure
        self.statusKey = statusKey
        self.actionKey = actionKey
        self.fetchedAt = fetchedAt
        self.resolvedAt = resolvedAt
        self.origin = origin
        self.completion = completion
    }
}

public struct XAIExperimentalWeeklyInput: Sendable {
    public let settings: AppSettings
    public let intent: UsageRefreshIntent
    public let ticket: XAIRefreshTicket
    public let now: Date

    public init(settings: AppSettings, intent: UsageRefreshIntent, ticket: XAIRefreshTicket, now: Date) {
        self.settings = settings
        self.intent = intent
        self.ticket = ticket
        self.now = now
    }
}

public enum XAISink: String, Sendable {
    case usageHistory
    case limitHistory
    case export
    case snapshotExport
    case capacityEvidence
    case capacityAssessment
    case capacityPresentation
    case capacityRuntime
    case capacityAlert
    case capacityForecast
    case notification
    case capacityExportSection
    case capacityObservationExport
}

public enum XAISinkExclusion: Equatable, Sendable {
    case excludedExperimentalOAuthWeekly(provider: Provider, sink: XAISink)
}

public struct XAIAdmission<T: Sendable>: Sendable {
    public let accepted: [T]
    public let exclusions: [XAISinkExclusion]

    public init(accepted: [T], exclusions: [XAISinkExclusion]) {
        self.accepted = accepted
        self.exclusions = exclusions
    }
}

public enum XAISinkAdmission {
    /// Element-filter experimental OAuth weekly envelopes before durable snapshot sinks.
    public static func admitSnapshots(
        _ snapshots: [XAIProvenancedSnapshot],
        sink: XAISink
    ) -> XAIAdmission<ProviderSnapshot> {
        var accepted: [ProviderSnapshot] = []
        var exclusions: [XAISinkExclusion] = []
        accepted.reserveCapacity(snapshots.count)
        for envelope in snapshots {
            switch envelope.provenance {
            case .standard:
                accepted.append(envelope.storage)
            case .experimentalOAuthWeekly:
                exclusions.append(.excludedExperimentalOAuthWeekly(provider: envelope.storage.provider, sink: sink))
            }
        }
        return XAIAdmission(accepted: accepted, exclusions: exclusions)
    }

    /// Element-filter experimental OAuth weekly envelopes before capacity observation sinks.
    public static func admitObservations(
        _ observations: [XAIProvenancedObservation],
        sink: XAISink
    ) -> XAIAdmission<CapacityObservation> {
        var accepted: [CapacityObservation] = []
        var exclusions: [XAISinkExclusion] = []
        accepted.reserveCapacity(observations.count)
        for envelope in observations {
            switch envelope.provenance {
            case .standard:
                accepted.append(envelope.storage)
            case .experimentalOAuthWeekly:
                exclusions.append(.excludedExperimentalOAuthWeekly(provider: envelope.storage.seriesID.provider, sink: sink))
            }
        }
        return XAIAdmission(accepted: accepted, exclusions: exclusions)
    }
}

public struct LimitHistoryRecordResult: Equatable, Sendable {
    public let samples: [ProviderLimitSample]
    public let recoveryStatus: CapacityPersistenceStatus
    public let exclusions: [XAISinkExclusion]

    public init(
        samples: [ProviderLimitSample],
        recoveryStatus: CapacityPersistenceStatus,
        exclusions: [XAISinkExclusion] = []
    ) {
        self.samples = samples
        self.recoveryStatus = recoveryStatus
        self.exclusions = exclusions
    }
}

public struct NotificationRuleEvaluation: Equatable, Sendable {
    public let events: [AlertEvent]
    public let exclusions: [XAISinkExclusion]

    public init(events: [AlertEvent], exclusions: [XAISinkExclusion] = []) {
        self.events = events
        self.exclusions = exclusions
    }
}

public struct XAIExecutionCapability: Sendable, Equatable {
    public let isSandboxed: Bool

    public init(isSandboxed: Bool) {
        self.isSandboxed = isSandboxed
    }

    public static let current = XAIExecutionCapability(
        isSandboxed: XAIExecutionCapability.readAppSandboxEntitlementFailClosed()
    )

    /// Fail-closed: missing/unavailable entitlement yields sandboxed == true.
    public static func readAppSandboxEntitlementFailClosed() -> Bool {
        #if canImport(Security) && os(macOS)
        guard let task = SecTaskCreateFromSelf(nil) else { return true }
        var error: Unmanaged<CFError>?
        let value = SecTaskCopyValueForEntitlement(task, "com.apple.security.app-sandbox" as CFString, &error)
        if error != nil { return true }
        guard let value else { return false }
        if CFGetTypeID(value) != CFBooleanGetTypeID() { return true }
        return CFBooleanGetValue((value as! CFBoolean))
        #else
        return true
        #endif
    }
}

public protocol XAIExperimentalWeeklyService: Sendable {
    func refresh(_ input: XAIExperimentalWeeklyInput) async -> XAIRefreshResult
    func revoke(ticket: XAIRefreshTicket?) async
    func shutdown() async
}
