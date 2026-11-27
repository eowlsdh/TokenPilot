import Foundation

/// Month-to-date local spend projection, cache savings estimate, and daily pace delta.
///
/// Computed strictly from stored local usage events; estimates never represent provider billing
/// or official account invoices.
public struct SpendForecastSummary: Equatable, Sendable {
    public let monthToDateCostUSD: Decimal
    public let projectedMonthEndCostUSD: Decimal?
    public let estimatedCacheSavingsUSD: Decimal?
    public let todayVsSevenDayAveragePercent: Int?
    public let elapsedDaysInMonth: Int
    public let totalDaysInMonth: Int
    public let activeDaysThisMonth: Int

    public init(
        monthToDateCostUSD: Decimal,
        projectedMonthEndCostUSD: Decimal?,
        estimatedCacheSavingsUSD: Decimal?,
        todayVsSevenDayAveragePercent: Int?,
        elapsedDaysInMonth: Int,
        totalDaysInMonth: Int,
        activeDaysThisMonth: Int
    ) {
        self.monthToDateCostUSD = max(monthToDateCostUSD, 0)
        self.projectedMonthEndCostUSD = projectedMonthEndCostUSD
        self.estimatedCacheSavingsUSD = estimatedCacheSavingsUSD
        self.todayVsSevenDayAveragePercent = todayVsSevenDayAveragePercent
        self.elapsedDaysInMonth = max(elapsedDaysInMonth, 1)
        self.totalDaysInMonth = max(totalDaysInMonth, 1)
        self.activeDaysThisMonth = max(activeDaysThisMonth, 0)
    }

    public var hasForecast: Bool {
        projectedMonthEndCostUSD != nil ||
            estimatedCacheSavingsUSD != nil ||
            todayVsSevenDayAveragePercent != nil
    }
}

public enum SpendForecastService {
    /// Estimates month-to-date pace projection, cache discount savings, and today's pace delta.
    public static func forecast(
        events: [UsageEvent],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> SpendForecastSummary {
        let elapsedDays = max(calendar.component(.day, from: now), 1)
        let totalDays = max(calendar.range(of: .day, in: .month, for: now)?.count ?? 30, elapsedDays)

        var monthCost = Decimal(0)
        var cacheSavings = Decimal(0)
        var activeMonthDays = Set<Date>()
        var todayTokens = 0
        var sevenDayPrecedingTokens = 0

        let todayStart = calendar.startOfDay(for: now)
        let sevenDayWindowStart = calendar.date(byAdding: .day, value: -7, to: todayStart) ?? todayStart

        let savingsMultiplier = Decimal(75) / Decimal(100)
        let minimumReportedSavings = Decimal(1) / Decimal(100)

        for event in events {
            guard event.timestamp <= now else { continue }
            let eventDay = calendar.startOfDay(for: event.timestamp)

            if calendar.isDate(event.timestamp, equalTo: now, toGranularity: .month) {
                activeMonthDays.insert(eventDay)
                if let cost = event.estimatedCostUSD, cost > 0 {
                    monthCost += cost
                    if event.cacheReadTokens > 0 {
                        let denominator = max(
                            event.inputTokens + event.outputTokens + event.cacheCreationTokens + event.cacheReadTokens,
                            1
                        )
                        let blendedRate = cost / Decimal(denominator)
                        cacheSavings += blendedRate * Decimal(event.cacheReadTokens) * savingsMultiplier
                    }
                }
            }

            if eventDay == todayStart {
                todayTokens += event.totalTokens
            } else if eventDay >= sevenDayWindowStart && eventDay < todayStart {
                sevenDayPrecedingTokens += event.totalTokens
            }
        }

        let projectedCost: Decimal? = monthCost > 0
            ? (monthCost / Decimal(elapsedDays)) * Decimal(totalDays)
            : nil

        let reportedCacheSavings: Decimal? = cacheSavings >= minimumReportedSavings
            ? cacheSavings
            : nil

        let avgDaily7d = Double(sevenDayPrecedingTokens) / 7.0
        let deltaPercent: Int? = avgDaily7d >= 100
            ? Int(((Double(todayTokens) - avgDaily7d) / avgDaily7d * 100.0).rounded())
            : nil

        return SpendForecastSummary(
            monthToDateCostUSD: monthCost,
            projectedMonthEndCostUSD: projectedCost,
            estimatedCacheSavingsUSD: reportedCacheSavings,
            todayVsSevenDayAveragePercent: deltaPercent,
            elapsedDaysInMonth: elapsedDays,
            totalDaysInMonth: totalDays,
            activeDaysThisMonth: activeMonthDays.count
        )
    }
}
