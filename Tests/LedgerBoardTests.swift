import XCTest
@testable import TokenCore

/// The board answers "what will stop me first". These rules lived in the app target, which tests
/// cannot link, so nothing checked them.
final class LedgerBoardTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func window(
        _ id: String,
        remaining: Int?,
        resetInHours: Double? = 2,
        durationMinutes: Int? = 300,
        emptyInHours: Double? = nil,
        freshness: CapacityFreshness = .fresh
    ) -> LedgerWindow {
        LedgerWindow(
            id: id,
            provider: .claude,
            providerWindowID: id,
            label: id,
            seriesUnit: .percent,
            usedPercent: remaining.map { 100 - $0 },
            remainingPercent: remaining,
            resetAt: resetInHours.map { now.addingTimeInterval($0 * 3600) },
            durationMinutes: durationMinutes,
            observedAt: now,
            risk: .normal,
            freshness: freshness,
            eligibility: .percent,
            source: .providerReported,
            pace: emptyInHours.map {
                LedgerPaceInfo(
                    zone: .hot,
                    estimatedExhaustionAt: now.addingTimeInterval($0 * 3600),
                    hoursUntilExhaustion: $0,
                    hoursUntilReset: resetInHours ?? 0,
                    percentPerHour: 1
                )
            },
            valueText: nil
        )
    }

    private func assessment(
        _ provider: Provider,
        window: String,
        durationMinutes: Int,
        used: Int,
        resetInHours: Double,
        ageSeconds: TimeInterval = 0
    ) throws -> CapacityAssessment {
        let observedAt = now.addingTimeInterval(-ageSeconds)
        let observation = try CapacityObservation(
            seriesID: try CapacitySeriesID(
                provider: provider,
                providerWindowID: window,
                kind: provider == .codex ? .rolling : .fixedReset,
                unit: .percent,
                durationMinutes: durationMinutes
            ),
            observedAt: observedAt,
            resetAt: now.addingTimeInterval(resetInHours * 3600),
            value: try CapacityValue(usedPercent: used),
            authority: .providerReported,
            stability: .supported,
            freshnessPolicy: CapacityFreshnessPolicy(maximumAge: 900),
            comparability: .comparable,
            parserRevision: "test",
            now: observedAt
        )
        return CapacityAssessmentService().assess(observation, now: now)
    }

    private func board(
        _ assessments: [CapacityAssessment],
        snapshots: [ProviderSnapshot] = [],
        errors: [CapacityRefreshError] = [],
        enabled: [Provider]
    ) -> LedgerBoard {
        LedgerBoard.build(
            snapshots: snapshots,
            assessments: assessments,
            presentations: assessments.map { CapacityPresentationMapper().map($0) },
            errors: errors,
            enabledProviders: enabled,
            percentDisplay: .remaining,
            now: now
        )
    }

    // MARK: - What stops me first

    func testExhaustedThenRunningOutThenTheRestThenStale() {
        let ordered = [
            window("stale", remaining: 1, freshness: .stale),
            window("holding", remaining: 5, emptyInHours: 3),
            window("running-out", remaining: 40, emptyInHours: 1),
            window("exhausted", remaining: 0)
        ].sorted(by: LedgerBoard.isMoreBinding)

        XCTAssertEqual(ordered.map(\.id), ["exhausted", "running-out", "holding", "stale"])
    }

    /// Among windows that will not last, the one that fails earliest in its own cycle leads, even
    /// with more left on the meter.
    func testRunningOutIsRankedByHowEarlyItRunsOut() {
        let weekly = window("weekly", remaining: 60, resetInHours: 100, durationMinutes: 10_080, emptyInHours: 20)
        let session = window("session", remaining: 10, resetInHours: 2, emptyInHours: 1.5)

        XCTAssertTrue(LedgerBoard.isMoreBinding(weekly, session))
        XCTAssertFalse(LedgerBoard.isMoreBinding(session, weekly))
    }

    func testOtherwiseLessLeftThenSoonerResetThenIDDecides() {
        let ordered = [
            window("d", remaining: 50, resetInHours: nil),
            window("c", remaining: 50, resetInHours: 4),
            window("b", remaining: 50, resetInHours: 4),
            window("a", remaining: 50, resetInHours: 1),
            window("e", remaining: 20, resetInHours: 9)
        ].sorted(by: LedgerBoard.isMoreBinding)

        XCTAssertEqual(ordered.map(\.id), ["e", "a", "b", "c", "d"])
    }

    // MARK: - The board

    func testProvidersFollowTheSameOrderAndThoseWithoutAPercentageComeLast() throws {
        let result = board(
            [
                try assessment(.claude, window: "five-hour", durationMinutes: 300, used: 20, resetInHours: 2),
                try assessment(.claude, window: "seven-day", durationMinutes: 10_080, used: 30, resetInHours: 100),
                try assessment(.codex, window: "rolling", durationMinutes: 300, used: 70, resetInHours: 2)
            ],
            snapshots: [ProviderSnapshot(provider: .kiro, updatedAt: now)],
            errors: [CapacityRefreshError(provider: .deepseek, category: .sourceUnavailable, code: "test", redactedMessage: "unavailable")],
            enabled: [.kiro, .deepseek, .gemini, .claude, .codex]
        )

        // 70% gone after three of five hours empties before the reset; Claude's windows do not.
        XCTAssertEqual(result.providers.map(\.provider), [.codex, .claude, .deepseek, .kiro])
        XCTAssertEqual(result.binding?.provider, .codex)
        XCTAssertEqual(result.providers[1].percentWindows.map(\.label), ["7d", "5h"])
        XCTAssertEqual(result.providers[2].errorMessage, "unavailable")
    }

    func testAStaleReadingLeadsOnlyWhenNothingIsFresh() throws {
        let stale = try assessment(.codex, window: "rolling", durationMinutes: 300, used: 99, resetInHours: 2, ageSeconds: 3_600)
        let fresh = try assessment(.claude, window: "five-hour", durationMinutes: 300, used: 10, resetInHours: 2)

        XCTAssertEqual(board([stale, fresh], enabled: [.claude, .codex]).binding?.provider, .claude)
        XCTAssertEqual(board([stale], enabled: [.claude, .codex]).binding?.provider, .codex)
        XCTAssertNil(board([], enabled: [.claude, .codex]).binding)
    }

    /// Everywhere else reads the first snapshot of a provider. The board trapped on the second.
    func testASecondSnapshotOfAProviderIsIgnored() {
        let result = board(
            [],
            snapshots: [
                ProviderSnapshot(provider: .claude, updatedAt: now, statusMessage: "first"),
                ProviderSnapshot(provider: .claude, updatedAt: now, statusMessage: "second")
            ],
            enabled: [.claude]
        )
        XCTAssertEqual(result.providers.map(\.snapshot?.statusMessage), ["first"])
    }

    // MARK: - The elapsed tick

    func testElapsedFractionRunsFromZeroToOne() throws {
        let subject = window("five-hour", remaining: 50, resetInHours: 5)
        let start = now
        let reset = now.addingTimeInterval(5 * 3600)

        XCTAssertEqual(try XCTUnwrap(subject.elapsedFraction(now: start)), 0, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(subject.elapsedFraction(now: start.addingTimeInterval(2.5 * 3600))), 0.5, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(subject.elapsedFraction(now: reset)), 1, accuracy: 0.0001)
        XCTAssertNil(subject.elapsedFraction(now: start.addingTimeInterval(-1)), "the reset is further away than the window is long")
        XCTAssertNil(subject.elapsedFraction(now: reset.addingTimeInterval(1)), "the window is over")
    }

    func testElapsedFractionNeedsALengthAndAReset() {
        XCTAssertNil(window("no-length", remaining: 50, durationMinutes: nil).elapsedFraction(now: now))
        XCTAssertNil(window("zero-length", remaining: 50, durationMinutes: 0).elapsedFraction(now: now))
        XCTAssertNil(window("no-reset", remaining: 50, resetInHours: nil).elapsedFraction(now: now))
    }

    // MARK: - Copy

    func testKoreanAndEnglishCoverTheSameKeys() {
        XCTAssertEqual(Set(LedgerL10n.ko.keys).symmetricDifference(LedgerL10n.en.keys), [])
    }

    /// The same arguments are formatted into either language, so a `%@` facing a `%d` reads memory
    /// that is not a string.
    func testKoreanAndEnglishTakeTheSameArguments() throws {
        let specifier = try NSRegularExpression(pattern: "%(?:([0-9]+)\\$)?[0-9.]*(?:l|ll)?([@dfsu%])")
        func arguments(_ text: String) -> [String] {
            var next = 0
            let found = specifier.matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match -> (Int, String)? in
                guard let type = Range(match.range(at: 2), in: text).map({ String(text[$0]) }), type != "%" else { return nil }
                next += 1
                let position = Range(match.range(at: 1), in: text).flatMap { Int(text[$0]) } ?? next
                return (position, type)
            }
            return found.sorted { $0.0 < $1.0 }.map(\.1)
        }

        for (key, english) in LedgerL10n.en {
            XCTAssertEqual(arguments(LedgerL10n.ko[key] ?? ""), arguments(english), key)
        }
    }
}
