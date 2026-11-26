import Foundation
import os

/// One ranked model row on a shareable usage summary card.
public struct UsageShareCardModelShare: Equatable, Identifiable, Sendable {
    public var id: String { name }
    public let name: String
    public let tokens: Int
    public let share: Double

    public init(name: String, tokens: Int, share: Double) {
        self.name = name
        self.tokens = max(tokens, 0)
        self.share = min(max(share, 0), 1)
    }
}

/// One trailing day bar on a shareable usage summary card.
public struct UsageShareCardDayBar: Equatable, Identifiable, Sendable {
    public let id: String
    public let label: String
    public let tokens: Int
    public let fraction: Double

    public init(id: String, label: String, tokens: Int, fraction: Double) {
        self.id = id
        self.label = label
        self.tokens = max(tokens, 0)
        self.fraction = min(max(fraction, 0), 1)
    }
}

/// Privacy-safe summary data used to render a shareable PNG usage card.
/// Contains only aggregate token, cost, cache, streak, and model totals —
/// never local paths, project names, prompts, responses, or credentials.
public struct UsageShareCardData: Equatable, Sendable {
    public let period: HistoryPeriod
    public let totalTokens: Int
    public let estimatedCostUSD: Decimal
    public let cacheHitRate: Double?
    public let requestCount: Int
    public let activeStreakDays: Int
    public let topModels: [UsageShareCardModelShare]
    public let dailyBars: [UsageShareCardDayBar]
    public let isSampleData: Bool
    public let generatedAt: Date

    public init(
        period: HistoryPeriod,
        totalTokens: Int,
        estimatedCostUSD: Decimal,
        cacheHitRate: Double?,
        requestCount: Int,
        activeStreakDays: Int,
        topModels: [UsageShareCardModelShare],
        dailyBars: [UsageShareCardDayBar],
        isSampleData: Bool,
        generatedAt: Date
    ) {
        self.period = period
        self.totalTokens = max(totalTokens, 0)
        self.estimatedCostUSD = max(estimatedCostUSD, 0)
        self.cacheHitRate = cacheHitRate.map { min(max($0, 0), 1) }
        self.requestCount = max(requestCount, 0)
        self.activeStreakDays = max(activeStreakDays, 0)
        self.topModels = topModels
        self.dailyBars = dailyBars
        self.isSampleData = isSampleData
        self.generatedAt = generatedAt
    }
}

/// Builds redacted, deterministic share card payloads from local usage events.
public enum UsageShareCardService {
    private static let maxModelNameLength = 36
    private static let dayFormatter = OSAllocatedUnfairLock(initialState: {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "E"
        return formatter
    }())
    private static let isoDayFormatter = OSAllocatedUnfairLock(initialState: {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }())

    public static func build(
        period: HistoryPeriod,
        periodEvents: [UsageEvent],
        allTimeEvents: [UsageEvent],
        isSampleData: Bool,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> UsageShareCardData {
        let totalTokens = periodEvents.reduce(0) { $0 + max($1.totalTokens, 0) }
        let costSummary = CostEfficiencyService.summary(events: periodEvents, now: now, calendar: calendar)
        let cacheSummary = CacheEfficiencyService.summary(events: periodEvents, now: now, calendar: calendar)
        let cacheDenominator = cacheSummary.inputTokens + cacheSummary.cacheReadTokens
        let cacheHitRate: Double? = cacheDenominator > 0 ? cacheSummary.cacheHitRate : nil
        let streak = UsageStreakService.streak(events: allTimeEvents, now: now, calendar: calendar)

        return UsageShareCardData(
            period: period,
            totalTokens: totalTokens,
            estimatedCostUSD: costSummary.totalCostUSD ?? 0,
            cacheHitRate: cacheHitRate,
            requestCount: costSummary.requestCount,
            activeStreakDays: streak.currentDays,
            topModels: buildTopModels(from: periodEvents, totalTokens: totalTokens),
            dailyBars: buildDailyBars(from: allTimeEvents, now: now, calendar: calendar),
            isSampleData: isSampleData,
            generatedAt: now
        )
    }

    private static func buildTopModels(from events: [UsageEvent], totalTokens: Int) -> [UsageShareCardModelShare] {
        var tokensByModel: [String: Int] = [:]
        for event in events {
            guard let name = sanitizedModelName(event.model) else { continue }
            tokensByModel[name, default: 0] += max(event.totalTokens, 0)
        }
        return tokensByModel
            .filter { $0.value > 0 }
            .sorted { lhs, rhs in
                if lhs.value != rhs.value { return lhs.value > rhs.value }
                return lhs.key < rhs.key
            }
            .prefix(3)
            .map { name, tokens in
                let share = totalTokens > 0 ? Double(tokens) / Double(totalTokens) : 0
                return UsageShareCardModelShare(name: name, tokens: tokens, share: share)
            }
    }

    private static func buildDailyBars(from events: [UsageEvent], now: Date, calendar: Calendar) -> [UsageShareCardDayBar] {
        let today = calendar.startOfDay(for: now)
        let firstDay = calendar.date(byAdding: .day, value: -6, to: today) ?? today

        var tokensByDay: [Date: Int] = [:]
        for event in events where event.timestamp >= firstDay && event.timestamp <= now.addingTimeInterval(1) {
            let day = calendar.startOfDay(for: event.timestamp)
            tokensByDay[day, default: 0] += max(event.totalTokens, 0)
        }

        let dayCounts: [(date: Date, tokens: Int)] = (0..<7).reversed().map { offset in
            let date = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            return (date, tokensByDay[date] ?? 0)
        }
        let peak = max(dayCounts.map(\.tokens).max() ?? 0, 1)

        return dayCounts.map { date, tokens in
            let id = isoDayFormatter.withLock { formatter in
                formatter.timeZone = calendar.timeZone
                return formatter.string(from: date)
            }
            let label = dayFormatter.withLock { formatter in
                formatter.timeZone = calendar.timeZone
                return formatter.string(from: date)
            }
            let fraction = tokens > 0 ? Double(tokens) / Double(peak) : 0
            return UsageShareCardDayBar(id: id, label: label, tokens: tokens, fraction: fraction)
        }
    }

    private static func sanitizedModelName(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        // Never allow local file path fragments into a shareable image payload.
        let clean = trimmed.contains("/")
            ? String(trimmed.split(separator: "/").last ?? "")
            : trimmed
        let normalized = clean.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return nil }
        if normalized.count <= maxModelNameLength {
            return normalized
        }
        return String(normalized.prefix(maxModelNameLength - 1)) + "…"
    }
}
