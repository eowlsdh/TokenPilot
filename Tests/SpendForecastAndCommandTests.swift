import XCTest
@testable import TokenCore

final class SpendForecastAndCommandTests: XCTestCase {
    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }

    func testEmptyEventsProducesNoForecast() {
        let now = utcCalendar.date(from: DateComponents(year: 2026, month: 11, day: 15, hour: 12)) ?? Date()
        let summary = SpendForecastService.forecast(events: [], now: now, calendar: utcCalendar)

        XCTAssertEqual(summary.monthToDateCostUSD, 0)
        XCTAssertNil(summary.projectedMonthEndCostUSD)
        XCTAssertNil(summary.estimatedCacheSavingsUSD)
        XCTAssertNil(summary.todayVsSevenDayAveragePercent)
        XCTAssertFalse(summary.hasForecast)
    }

    func testForecastProjectsMonthEndCostAndCacheSavings() throws {
        let now = try XCTUnwrap(utcCalendar.date(from: DateComponents(year: 2026, month: 11, day: 15, hour: 12)))
        let earlier = try XCTUnwrap(utcCalendar.date(from: DateComponents(year: 2026, month: 11, day: 10, hour: 12)))

        let events = [
            UsageEvent(
                provider: .claude,
                timestamp: earlier,
                inputTokens: 1_000,
                outputTokens: 500,
                cacheReadTokens: 8_500,
                requestCount: 5,
                estimatedCostUSD: Decimal(string: "10.00"),
                source: "claude-statusline",
                dataSource: .officialStatusline
            ),
            UsageEvent(
                provider: .claude,
                timestamp: now,
                inputTokens: 1_000,
                outputTokens: 500,
                cacheReadTokens: 0,
                requestCount: 3,
                estimatedCostUSD: Decimal(string: "5.00"),
                source: "claude-statusline",
                dataSource: .officialStatusline
            )
        ]

        let summary = SpendForecastService.forecast(events: events, now: now, calendar: utcCalendar)
        XCTAssertEqual(summary.elapsedDaysInMonth, 15)
        XCTAssertEqual(summary.totalDaysInMonth, 30)
        XCTAssertEqual(summary.activeDaysThisMonth, 2)
        XCTAssertEqual(summary.monthToDateCostUSD, Decimal(string: "15.00"))
        XCTAssertEqual(summary.projectedMonthEndCostUSD, Decimal(string: "30.00"))
        // 8500 / 10000 * $10.00 * 0.75 = $6.375
        let savings = try XCTUnwrap(summary.estimatedCacheSavingsUSD)
        XCTAssertGreaterThan(savings, Decimal(string: "6.30") ?? 0)
        XCTAssertLessThan(savings, Decimal(string: "6.45") ?? 10)
        XCTAssertTrue(summary.hasForecast)
    }

    func testForecastCalculatesPositiveAndNegativePaceDeltaAgainstTrailingSevenDays() throws {
        let now = try XCTUnwrap(utcCalendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 12)))
        var precedingEvents: [UsageEvent] = []
        for dayOffset in 1...7 {
            let timestamp = try XCTUnwrap(utcCalendar.date(byAdding: .day, value: -dayOffset, to: now))
            precedingEvents.append(
                UsageEvent(
                    provider: .codex,
                    timestamp: timestamp,
                    inputTokens: 600,
                    outputTokens: 400,
                    requestCount: 2,
                    estimatedCostUSD: Decimal(string: "1.00"),
                    source: "codex-session",
                    dataSource: .localLog
                )
            )
        }

        let busyToday = UsageEvent(
            provider: .codex,
            timestamp: now,
            inputTokens: 1_500,
            outputTokens: 500,
            requestCount: 4,
            estimatedCostUSD: Decimal(string: "2.00"),
            source: "codex-session",
            dataSource: .localLog
        )
        let positiveSummary = SpendForecastService.forecast(events: precedingEvents + [busyToday], now: now, calendar: utcCalendar)
        XCTAssertEqual(positiveSummary.todayVsSevenDayAveragePercent, 100)

        let quietToday = UsageEvent(
            provider: .codex,
            timestamp: now,
            inputTokens: 300,
            outputTokens: 200,
            requestCount: 1,
            estimatedCostUSD: Decimal(string: "0.50"),
            source: "codex-session",
            dataSource: .localLog
        )
        let negativeSummary = SpendForecastService.forecast(events: precedingEvents + [quietToday], now: now, calendar: utcCalendar)
        XCTAssertEqual(negativeSummary.todayVsSevenDayAveragePercent, -50)
    }

    func testQuickCommandFilteringSupportsLocalizedAndKeywordSearch() {
        let all = QuickCommandService.filter(query: "  ", localizedTitle: { $0 }, localizedSubtitle: { $0 })
        XCTAssertEqual(all.count, QuickCommandService.standardCommands.count)

        let koreanHud = QuickCommandService.filter(
            query: "플로팅",
            localizedTitle: { TokenPilotLocalizer.localized($0, language: .ko) },
            localizedSubtitle: { TokenPilotLocalizer.localized($0, language: .ko) }
        )
        XCTAssertTrue(koreanHud.contains(where: { $0.id == .toggleFloatingHUD }))

        let shareMatches = QuickCommandService.filter(
            query: "threads",
            localizedTitle: { $0 },
            localizedSubtitle: { $0 }
        )
        XCTAssertTrue(shareMatches.contains(where: { $0.id == .openShareCard }))

        let emptyMatches = QuickCommandService.filter(
            query: "definitely-not-a-command-xyz",
            localizedTitle: { $0 },
            localizedSubtitle: { $0 }
        )
        XCTAssertTrue(emptyMatches.isEmpty)
    }

    func testFlagshipLocalizationKeysCoverAllFiveShippedLanguages() throws {
        let rootURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let catalogURL = rootURL.appendingPathComponent("Sources/TokenApp/Resources/Localizable.xcstrings")
        let catalogData = try Data(contentsOf: catalogURL)
        let catalog = try XCTUnwrap(try JSONSerialization.jsonObject(with: catalogData) as? [String: Any])
        let strings = try XCTUnwrap(catalog["strings"] as? [String: [String: Any]])

        let newKeys = [
            "Aurora",
            "Commands",
            "Quick actions",
            "Show Floating HUD",
            "Hide Floating HUD",
            "Close HUD",
            "Toggle Floating HUD",
            "Type a command…",
            "Close commands",
            "No matching commands",
            "Spend forecast",
            "Month-to-date",
            "Projected month-end",
            "Est. cache savings",
            "Based on month-to-date local activity; estimated only, not provider billing.",
            "Refresh all providers",
            "Toggle remaining vs used percent",
            "Share Card",
            "1h"
        ]

        let languages: [(TokenPilotLanguage, String)] = [
            (.en, "en"),
            (.ko, "ko"),
            (.ja, "ja"),
            (.zhHans, "zh-Hans"),
            (.zhHant, "zh-Hant")
        ]

        for key in newKeys {
            let entry = try XCTUnwrap(strings[key], "Missing key in Localizable.xcstrings: \(key)")
            let localizations = try XCTUnwrap(entry["localizations"] as? [String: [String: Any]])
            for (language, catalogCode) in languages {
                let localizedString = TokenPilotLocalizer.localized(key, language: language)
                XCTAssertFalse(localizedString.isEmpty, "Empty runtime translation for \(key) in \(catalogCode)")
                let catalogEntry = try XCTUnwrap(localizations[catalogCode], "Missing catalog locale \(catalogCode) for \(key)")
                let unit = try XCTUnwrap(catalogEntry["stringUnit"] as? [String: String])
                XCTAssertEqual(unit["value"], localizedString, "Runtime and xcstrings mismatch for \(key) in \(catalogCode)")
            }
        }
    }
}
