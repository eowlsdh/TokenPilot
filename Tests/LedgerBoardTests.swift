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
            kind: .fixedReset,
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
        ageSeconds: TimeInterval = 0,
        authority: CapacityAuthority = .providerReported,
        stability: CapacityStability = .supported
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
            authority: authority,
            stability: stability,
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
        enabled: [Provider],
        language: TokenPilotLanguage = .en
    ) -> LedgerBoard {
        LedgerBoard.build(
            snapshots: snapshots,
            assessments: assessments,
            presentations: assessments.map { CapacityPresentationMapper().map($0) },
            errors: errors,
            enabledProviders: enabled,
            percentDisplay: .remaining,
            language: language,
            now: now
        )
    }

    // MARK: - Wording

    /// "잔액" is a word in Korean; "5h" is a unit and stays one.
    func testWindowLabelsAreLocalized() throws {
        let named = [
            "balance": "Balance", "session-cost": "Session", "rate-limit": "Limit", "zai-tokens-limit": "Limit", "usage-limits": "Limit",
            "credits-used": "Credits", "openrouter-credits": "Credits", "context": "Context", "context-percent": "Context",
            "jetbrains-quota": "Quota", "minimax-token-plan": "Plan"
        ]
        for (id, english) in named {
            XCTAssertEqual(LedgerBoard.windowName(id, .en), english)
            let korean = LedgerBoard.windowName(id, .ko)
            XCTAssertNil(korean.rangeOfCharacter(from: CharacterSet(charactersIn: "a"..."z").union(CharacterSet(charactersIn: "A"..."Z"))), korean)
        }
        for id in ["five-hour", "seven-day", "daily-requests", "opencode-go-rolling", "opencode-go-monthly"] {
            XCTAssertEqual(LedgerBoard.windowName(id, .ko), LedgerBoard.windowName(id, .en))
        }

        let kiro = ProviderSnapshot(provider: .kiro, updatedAt: now, confidence: .medium, dataSource: .localLog, contextWindowUsedPercent: 95)
        let context = CapacityObservationFactory.observations(from: kiro, settings: AppSettings(), observedAt: now)
            .map { CapacityAssessmentService().assess($0, now: now) }
        XCTAssertEqual(board(context, enabled: [.kiro], language: .ko).providers.first?.valueWindows.first?.label, "컨텍스트")
        XCTAssertFalse(LedgerSource.providerReported.label(.ko).contains("provider"))
    }

    /// A bare "1980" or "210" says nothing about what was counted.
    func testCountsCarryTheirUnit() {
        XCTAssertEqual(LedgerBoard.countText("210", "count.requests", .ko), "요청 210회")
        XCTAssertEqual(LedgerBoard.countText("1980", "count.tokens", .en), "\(TokenPilotFormatters.compactNumber(1980)) tokens")
        XCTAssertEqual(LedgerBoard.countText("?", "count.tokens", .en), "? tokens")
    }

    /// Grok's context and DeepSeek's last known balance come with no evidence. The board used to call
    /// them "no value", or show the first-run screen when nothing else was connected.
    func testValuesWithoutEvidenceAreStillShown() throws {
        let grok = ProviderSnapshot(provider: .xai, updatedAt: now, confidence: .low, dataSource: .localLog, contextWindowUsedPercent: 30)
        let alone = board([], snapshots: [grok], enabled: [.xai])
        XCTAssertFalse(alone.needsSetup)
        XCTAssertNil(alone.binding, "a context window is not a limit")
        let context = try XCTUnwrap(alone.providers.first?.valueWindows.first)
        XCTAssertEqual([context.label, context.valueText, context.source.label(.en)], ["Context", "70%", LedgerSource.localActivity.label(.en)])
        XCTAssertEqual(context.eligibility, .ineligible)

        let cached = ProviderSnapshot(
            provider: .deepseek, updatedAt: now, confidence: .medium, dataSource: .officialTelemetry, isStale: true,
            balance: ProviderBalance(currency: "USD", toppedUpBalance: 12)
        )
        let failed = CapacityRefreshError(provider: .deepseek, category: .sourceUnavailable, code: "test", redactedMessage: "unavailable")
        let deepSeek = try XCTUnwrap(board([], snapshots: [cached], errors: [failed], enabled: [.deepseek]).providers.first)
        XCTAssertEqual(deepSeek.valueWindows.map(\.valueText), [TokenPilotFormatters.cost(12)])
        XCTAssertEqual(deepSeek.valueWindows.first?.freshness, .stale)
        XCTAssertEqual(deepSeek.rowCaption(language: .en, now: now).warning, "stale")
    }

    /// Everything else brings evidence. When it is missing, the reading was withheld (the alert files
    /// need recovery, say), and OpenCode's "balance" is what a session cost, not money left.
    func testAWithheldReadingIsNotShownFromTheSnapshot() {
        let balance = ProviderBalance(currency: "USD", toppedUpBalance: 12)
        let withheld = [
            ProviderSnapshot(provider: .opencode, updatedAt: now, confidence: .medium, dataSource: .localLog, balance: balance),
            ProviderSnapshot(provider: .deepseek, updatedAt: now, confidence: .high, dataSource: .officialTelemetry, balance: balance),
            ProviderSnapshot(provider: .kiro, updatedAt: now, confidence: .medium, dataSource: .localLog, contextWindowUsedPercent: 40)
        ]
        let result = board([], snapshots: withheld, enabled: [.opencode, .deepseek, .kiro])
        XCTAssertEqual(result.providers.count, 3)
        for provider in result.providers {
            XCTAssertTrue(provider.windows.isEmpty, provider.provider.rawValue)
        }
    }

    // MARK: - Sample data

    /// Sample snapshots carry no evidence, on purpose: nothing about them may reach the history or the
    /// alerts. Without limits of their own the preview would be a list of blanks.
    func testSampleSnapshotsFillTheBoardAndSaySo() throws {
        let samples = MockDataService().snapshots(referenceDate: now)
        let result = board([], snapshots: samples, enabled: [.claude, .codex, .gemini])
        XCTAssertEqual(result.binding?.provider, .claude)
        XCTAssertFalse(result.needsSetup)
        for provider in result.providers {
            XCTAssertFalse(provider.windows.isEmpty, provider.provider.rawValue)
            XCTAssertEqual(Set(provider.windows.map { $0.source.label(.en) }), ["sample data"])
            XCTAssertEqual(Set(provider.windows.map(\.eligibility)), [.ineligible])
        }
        XCTAssertEqual(result.providers.first { $0.provider == .gemini }?.valueWindows.first?.valueText, "210 requests")

        let real = try assessment(.claude, window: "five-hour", durationMinutes: 300, used: 10, resetInHours: 2)
        let mixed = board([real], snapshots: samples, enabled: [.claude])
        XCTAssertEqual(mixed.providers.first?.windows.map(\.source), [.providerReported], "a real reading is never mixed with a sample")
    }

    // MARK: - First run

    /// Every adapter answers, even with nothing to report, so an empty list never happens. What tells a
    /// first run apart is that nobody has anything to show.
    func testNeedsSetupOnlyWithoutAnyRealValue() throws {
        let blank = [ProviderSnapshot(provider: .claude), ProviderSnapshot(provider: .codex)]
        let enabled: [Provider] = [.claude, .codex]
        XCTAssertTrue(board([], enabled: enabled).needsSetup)
        XCTAssertTrue(board([], snapshots: blank, enabled: enabled).needsSetup)

        let usedToday = [ProviderSnapshot(provider: .claude), ProviderSnapshot(provider: .codex, todayTokens: 1)]
        XCTAssertFalse(board([], snapshots: usedToday, enabled: enabled).needsSetup)
        let usedYesterday = ProviderSnapshot(provider: .codex, events: [
            UsageEvent(provider: .codex, timestamp: now.addingTimeInterval(-86_400), inputTokens: 1, source: "test")
        ])
        XCTAssertFalse(board([], snapshots: [usedYesterday], enabled: enabled).needsSetup, "a quiet day is not a first run")
        let untouched = try assessment(.claude, window: "five-hour", durationMinutes: 300, used: 0, resetInHours: 5)
        XCTAssertFalse(board([untouched], snapshots: blank, enabled: enabled).needsSetup, "0% used is a value")

        func error(_ category: CapacityRefreshErrorCategory) -> CapacityRefreshError {
            CapacityRefreshError(provider: .codex, category: category, code: "x", redactedMessage: "x")
        }
        XCTAssertFalse(board([], snapshots: blank, errors: [error(.timeout)], enabled: enabled).needsSetup, "a failure must not pass for a first run")
        XCTAssertTrue(board([], snapshots: blank, errors: [error(.disabled)], enabled: []).needsSetup, "switched off is not a failure")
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

    /// Ratios this close used to fall through to the remaining percentage, pair by pair, which put a
    /// before b, b before c and c before a.
    func testNearlyEqualProjectionsStillSortConsistently() {
        let a = window("a", remaining: 10, resetInHours: 10, emptyInHours: 5.0015)
        let b = window("b", remaining: 20, resetInHours: 10, emptyInHours: 5.0008)
        let c = window("c", remaining: 30, resetInHours: 10, emptyInHours: 5.0000)
        for order in [[a, b, c], [c, b, a], [b, a, c]] {
            XCTAssertEqual(order.sorted(by: LedgerBoard.isMoreBinding).map(\.id), ["c", "b", "a"])
        }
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
    /// Every reading that aged past its limit was relabelled as reported by the provider, including
    /// numbers the user had typed in.
    func testStaleWindowsKeepTheirRealSource() throws {
        let sources: [(CapacityAuthority, CapacityStability, LedgerSource)] = [
            (.userEntered, .manual, .manual),
            (.localDerived, .supported, .localActivity),
            (.providerReported, .experimentalTransport, .experimental),
            (.providerReported, .compatibilityBridge, .bridge),
            (.providerReported, .supported, .providerReported)
        ]
        for (authority, stability, expected) in sources {
            for age in [0.0, 3600] {
                let reading = try assessment(
                    .codex, window: "primary", durationMinutes: 300, used: 40, resetInHours: 2,
                    ageSeconds: age, authority: authority, stability: stability
                )
                let window = try XCTUnwrap(board([reading], enabled: [.codex]).providers.first?.windows.first)
                XCTAssertEqual(window.source, expected, "\(authority) \(stability) after \(age)s")
                XCTAssertEqual(window.freshness, age == 0 ? .fresh : .stale, "age still shows, separately")
            }
        }
    }

    /// Five-hour window, two hours left, so three have passed. 51% used is on course to end with a
    /// third of the rest unspent, and the board warned that it would run out.
    func testPaceCopyMatchesTheProjection() throws {
        let cases: [(used: Int, ratio: Double, runsOut: Bool)] = [(31, 0.3, false), (51, 0.7, false), (64, 1.2, true)]
        for (used, ratio, runsOut) in cases {
            let reading = try assessment(.codex, window: "primary", durationMinutes: 300, used: used, resetInHours: 2)
            let zone = try XCTUnwrap(CapacityPaceService().pacingZone(observation: reading.observation, now: now))
            XCTAssertEqual(zone.burnRatio, ratio, accuracy: 0.02)

            let window = try XCTUnwrap(board([reading], enabled: [.codex]).binding)
            XCTAssertEqual(window.shortPace(), runsOut ? .risk : .holds, "ratio \(ratio)")
            for language in [TokenPilotLanguage.ko, .en] {
                let sentence = try XCTUnwrap(window.paceSentence(language: language, now: now))
                if runsOut {
                    let left = TokenPilotFormatters.compactRemainingTime(until: try XCTUnwrap(window.pace).estimatedExhaustionAt, now: now, language: language)
                    XCTAssertEqual(sentence, LedgerL10n.format("pace.runsOut", language, left))
                } else {
                    XCTAssertEqual(sentence, LedgerL10n.text("pace.holds", language), "ratio \(ratio)")
                }
                XCTAssertTrue(sentence.contains(language == .ko ? "(추정)" : "(est.)"), "a projection says it is one")
            }
        }
    }

    /// A long conversation fills the context window. That is not a quota: nothing resets, and
    /// starting a new session empties it. At 95% it used to outrank a real limit at 64%.
    func testContextWindowsNeverBecomeTheBindingLimit() throws {
        let kiro = ProviderSnapshot(
            provider: .kiro, updatedAt: now, confidence: .medium, dataSource: .localLog, contextWindowUsedPercent: 95
        )
        let context = CapacityObservationFactory.observations(from: kiro, settings: AppSettings(), observedAt: now)
            .map { CapacityAssessmentService().assess($0, now: now) }
        XCTAssertEqual(context.map(\.observation.seriesID.kind), [.context])
        let codex = try assessment(.codex, window: "primary", durationMinutes: 300, used: 64, resetInHours: 1)

        let both = board(context + [codex], snapshots: [kiro], enabled: [.kiro, .codex])
        XCTAssertEqual(both.binding?.provider, .codex)
        XCTAssertEqual(both.providers.map(\.provider), [.codex, .kiro])

        let only = board(context, snapshots: [kiro], enabled: [.kiro])
        XCTAssertNil(only.binding)
        let row = try XCTUnwrap(only.providers.first)
        XCTAssertNil(row.worst)
        XCTAssertEqual(row.valueWindows.map(\.valueText), ["5%"], "the row still has something to show")
        XCTAssertFalse(board(context, enabled: [.kiro]).providers[0].isStale, "a fresh reading, with or without a snapshot")
    }

    func testStaleWindowsHaveNoPace() throws {
        for age in [0.0, 3600] {
            let reading = try assessment(.codex, window: "primary", durationMinutes: 300, used: 64, resetInHours: 2, ageSeconds: age)
            let window = try XCTUnwrap(board([reading], enabled: [.codex]).binding)
            XCTAssertEqual(window.pace != nil, age == 0, "an hour-old number does not say how fast it is moving now")
            XCTAssertEqual(window.shortPace() != nil, age == 0)
        }
    }

    /// One hour into a week, 1% used reads as "empty in four days" and took the hero from a five-hour
    /// window with 40% left.
    func testAWindowThatJustStartedHasNoPace() throws {
        let weekly = try assessment(.codex, window: "secondary", durationMinutes: 10_080, used: 1, resetInHours: 167)
        let session = try assessment(.codex, window: "primary", durationMinutes: 300, used: 60, resetInHours: 1)
        let result = board([weekly, session], enabled: [.codex])
        XCTAssertEqual(result.binding?.label, "5h")
        XCTAssertNil(result.providers[0].percentWindows.first { $0.label == "7d" }?.pace)

        // Five percent of the window is enough to go on: 15 minutes of five hours, 8.4 hours of a week.
        for (minutes, hours) in [(300, 0.25), (10_080, 8.4)] {
            for (elapsed, hasPace) in [(hours - 0.02, false), (hours + 0.02, true)] {
                let reading = try assessment(.codex, window: "primary", durationMinutes: minutes, used: 10, resetInHours: Double(minutes) / 60 - elapsed)
                XCTAssertEqual(CapacityPaceService().projection(observation: reading.observation, now: now) != nil, hasPace, "\(minutes)m after \(elapsed)h")
            }
        }
    }

    /// Opening a row used to skip the tightest window, look for unused allowance only there, and hide
    /// an error whenever an older value was still on screen.
    func testExpandedDetailCoversEveryWindow() throws {
        let result = board(
            [
                try assessment(.codex, window: "primary", durationMinutes: 300, used: 64, resetInHours: 1),
                try assessment(.codex, window: "secondary", durationMinutes: 10_080, used: 10, resetInHours: 6),
                try assessment(.claude, window: "five-hour", durationMinutes: 300, used: 90, resetInHours: 2)
            ],
            errors: [CapacityRefreshError(provider: .codex, category: .sourceUnavailable, code: "test", redactedMessage: "unavailable")],
            enabled: [.claude, .codex]
        )
        XCTAssertEqual(result.binding?.provider, .claude)
        let codex = try XCTUnwrap(result.providers.first { $0.provider == .codex })
        let detail = codex.details(binding: result.binding, now: now)
        XCTAssertEqual(detail.map(\.window.label), ["5h", "7d"])
        XCTAssertEqual(detail.map(\.isRowWindow), [true, true], "the row already shows both numbers and bars")
        XCTAssertEqual(detail.map(\.showsReset), [false, false], "the row gives the first reset, the hint gives the second")
        XCTAssertEqual(detail.map(\.showsPace), [true, true])
        XCTAssertEqual(detail.map(\.showsUnusedHint), [false, true], "the week has room even though five hours is tighter")
        XCTAssertEqual(codex.errorBesideValue, "unavailable")

        // The hero has already said it for the binding window, so its row does not say it again.
        let claude = try XCTUnwrap(result.providers.first { $0.provider == .claude })
        let bound = claude.details(binding: result.binding, now: now)
        XCTAssertEqual(bound.map(\.showsPace), [false])
        XCTAssertEqual(bound.map(\.isEmpty), [true])
        XCTAssertNil(claude.errorBesideValue)

        // With no value the closed row carries the error, so the detail does not repeat it.
        let failed = board([], errors: [CapacityRefreshError(provider: .kiro, category: .sourceUnavailable, code: "test", redactedMessage: "unavailable")], enabled: [.kiro])
        XCTAssertEqual(failed.providers[0].errorMessage, "unavailable")
        XCTAssertNil(failed.providers[0].errorBesideValue)

        XCTAssertEqual(LedgerL10n.format("board.unusedHint", .en, "6h", 90), "Resets in 6h · 90% unused. Some of it is still there to use.")
    }

    func testCollapsedRowPicksTwoWindows() throws {
        let kiro = ProviderSnapshot(
            provider: .kiro, updatedAt: now, confidence: .medium, dataSource: .localLog, contextWindowUsedPercent: 95
        )
        let context = CapacityObservationFactory.observations(from: kiro, settings: AppSettings(), observedAt: now)
            .map { CapacityAssessmentService().assess($0, now: now) }
        let result = board(
            context + [
                try assessment(.codex, window: "rolling", durationMinutes: 43_200, used: 5, resetInHours: 400),
                try assessment(.codex, window: "secondary", durationMinutes: 10_080, used: 70, resetInHours: 40),
                try assessment(.codex, window: "primary", durationMinutes: 300, used: 40, resetInHours: 2),
                try assessment(.claude, window: "seven-day", durationMinutes: 10_080, used: 10, resetInHours: 100)
            ],
            snapshots: [kiro],
            enabled: [.claude, .codex, .kiro]
        )
        func provider(_ id: Provider) throws -> LedgerProvider { try XCTUnwrap(result.providers.first { $0.provider == id }) }
        let codex = try provider(.codex)
        XCTAssertEqual(codex.worst?.label, "7d")
        XCTAssertEqual(codex.rowWindows.map(\.label), ["5h", "7d"], "the two tightest, shortest first, so the columns line up between providers")
        XCTAssertEqual(try provider(.claude).rowWindows.map(\.label), ["7d"])
        XCTAssertEqual(try provider(.kiro).rowWindows.map(\.label), [], "a context window is not a limit")

        // The month is not in the row, so opening it draws the number and bar; five hours needs only its reset.
        let detail = codex.details(binding: codex.worst, now: now)
        XCTAssertEqual(detail.map(\.window.label), ["7d", "5h", "30d"])
        XCTAssertEqual(detail.map(\.isRowWindow), [true, true, false])
        XCTAssertEqual(detail.map(\.showsReset), [false, true, true])
        XCTAssertEqual(detail[0].lines(language: .en, now: now), [])
        XCTAssertEqual(detail[1].lines(language: .en, now: now), ["5h · Resets in 2h · Holds until reset (est.)"])

        // The row already gives the only amount there is.
        XCTAssertEqual(try provider(.kiro).detailValues, [])
    }

    /// One block of the ruler is one hour, day or quarter of a day, so its length can be read without a legend.
    func testRulerDivisionsFollowTheWindow() {
        let expected: [(Int?, Int)] = [(300, 5), (1_440, 4), (10_080, 7), (240, 4), (4_320, 3), (43_200, 1), (90, 1), (nil, 1)]
        for (minutes, blocks) in expected {
            XCTAssertEqual(window("w", remaining: 50, durationMinutes: minutes).rulerDivisions, blocks, "\(minutes.map(String.init) ?? "no length")")
        }
    }

    /// The line under the name says when the tightest window resets, and warns only when there is
    /// something to warn about.
    func testRowCaptionWarnsOnlyWhenItMust() throws {
        func caption(_ assessments: [CapacityAssessment], errors: [CapacityRefreshError] = []) -> LedgerRowCaption {
            board(assessments, errors: errors, enabled: [.claude]).providers[0].rowCaption(language: .en, now: now)
        }
        XCTAssertEqual(
            caption([try assessment(.claude, window: "five-hour", durationMinutes: 300, used: 20, resetInHours: 1)]),
            LedgerRowCaption(warning: nil, text: "5h · Resets in 1h")
        )
        XCTAssertEqual(
            caption([try assessment(.claude, window: "five-hour", durationMinutes: 300, used: 90, resetInHours: 2)]),
            LedgerRowCaption(warning: "At risk", text: "5h · Resets in 2h")
        )
        XCTAssertEqual(
            caption([try assessment(.claude, window: "five-hour", durationMinutes: 300, used: 90, resetInHours: 2, ageSeconds: 7_200)]),
            LedgerRowCaption(warning: "stale", text: "5h · Resets in 2h")
        )
        let error = CapacityRefreshError(provider: .claude, category: .sourceUnavailable, code: "test", redactedMessage: "unavailable")
        XCTAssertEqual(caption([], errors: [error]), LedgerRowCaption(warning: nil, text: "Failed · unavailable"))
    }

    func testErrorsAreShownInTheUsersLanguage() {
        let timeout = CapacityRefreshError(provider: .codex, category: .timeout, code: "refreshTimeout", redactedMessage: "Provider refresh exceeded the time limit.")
        // The one message with values in it, kept in English until it is shown.
        let probe = CapacityRefreshError(
            provider: .claude, category: .authenticationRequired, code: "claudeProbe.http401",
            redactedMessage: CapacityRefreshError.probeMessage(.claude, reason: "http401", language: .en)
        )
        XCTAssertEqual(probe.redactedMessage, "Claude Code experimental OAuth probe unavailable (http401).")

        let korean = board([], errors: [timeout, probe], enabled: [.claude, .codex], language: .ko)
        XCTAssertEqual(korean.providers.map(\.errorMessage), [
            "Claude Code 실험적 OAuth 사용량 확인을 할 수 없습니다 (http401).",
            "새로고침이 제한 시간을 넘겼습니다."
        ])
        let english = board([], errors: [timeout, probe], enabled: [.claude, .codex])
        XCTAssertEqual(english.providers.map(\.errorMessage), [probe.redactedMessage, timeout.redactedMessage])
    }

    /// "Never read: OAuth tokens, credential files" stopped being true once the opt-in lookups shipped.
    func testPrivacyCopyDisclosesOptInProbes() throws {
        let tools = ["Claude", "Codex", "Grok", "OpenCode Go", "Kiro"]
        for (language, consent, byDefault, never) in [
            (TokenPilotLanguage.ko, "동의", "기본값", "읽지 않습니다"), (.en, "consent", "by default", "never read"),
            (.ja, "同意", "初期設定", "読み取りません"), (.zhHans, "同意", "默认", "不会读取"), (.zhHant, "同意", "預設", "不會讀取")
        ] {
            let optIn = LedgerL10n.text("privacy.optIn", language)
            for word in tools + [consent] { XCTAssertTrue(optIn.contains(word), "\(language): \(word)") }
            let claim = LedgerL10n.text("privacy.never", language)
            XCTAssertTrue(claim.contains("OAuth") && claim.contains(byDefault), "the claim about tokens holds only until one is turned on")
            XCTAssertTrue(claim.contains(never))
        }

        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let document = try String(contentsOf: root.appendingPathComponent("docs/PRIVACY.md"), encoding: .utf8)
        let section = try XCTUnwrap(document.components(separatedBy: "\n## ").first { $0.hasPrefix("Opt-in usage lookups") })
        for word in tools + ["explicit consent", "off by default"] { XCTAssertTrue(section.contains(word), word) }
        // The Kiro request also carries an account identifier, which is more than "a token".
        XCTAssertTrue(section.contains("profile ARN"))
        XCTAssertFalse(document.contains("The only intentional exception"))
    }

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

    /// What is left is compared with the time left. The mark used to stay on the time gone, so half the
    /// window with half the quota looked right by accident and everything else did not.
    func testTheClockMarkIsOnTheSameTermsAsTheFill() throws {
        let subject = window("five-hour", remaining: 18, resetInHours: 2)

        XCTAssertEqual(try XCTUnwrap(subject.clockFraction(.remaining, now: now)), 0.4, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(subject.clockFraction(.used, now: now)), 0.6, accuracy: 0.0001)
        XCTAssertEqual(subject.clockText(.remaining, language: .en, now: now), "Time left: 40%")
        XCTAssertEqual(subject.clockText(.used, language: .en, now: now), "60% of the time gone")
        XCTAssertNil(window("no-reset", remaining: 50, resetInHours: nil).clockText(.remaining, language: .en, now: now))
    }

    /// Claude's readings are stored without a length, and the debug fixtures carry one, so the tick
    /// and the projection only ever showed up in screenshots.
    func testRealClaudeSnapshotGetsElapsedAndPace() throws {
        let snapshot = ProviderSnapshot(
            provider: .claude,
            updatedAt: now,
            fiveHour: LimitWindow(kind: .fiveHour, usedPercent: 58, resetAt: now.addingTimeInterval(51 * 60)),
            weekly: LimitWindow(kind: .weekly, usedPercent: 24, resetAt: now.addingTimeInterval(48 * 3600)),
            confidence: .high,
            dataSource: .officialStatusline
        )
        let observations = CapacityObservationFactory.observations(from: snapshot, settings: AppSettings(), observedAt: now)
        XCTAssertEqual(
            observations.map(\.seriesID.canonicalID),
            ["claude/five-hour/fixedReset/percent", "claude/seven-day/fixedReset/percent"],
            "alert rules and stored history are keyed by these"
        )

        let result = board(
            observations.map { CapacityAssessmentService().assess($0, now: now) },
            snapshots: [snapshot],
            enabled: [.claude]
        )
        let windows = try XCTUnwrap(result.providers.first).percentWindows
        let session = try XCTUnwrap(windows.first { $0.label == "5h" })
        let weekly = try XCTUnwrap(windows.first { $0.label == "7d" })

        XCTAssertEqual(session.durationMinutes, 300)
        XCTAssertEqual(try XCTUnwrap(session.elapsedFraction(now: now)), 0.83, accuracy: 0.01)
        XCTAssertNotNil(session.pace)
        XCTAssertEqual(weekly.durationMinutes, 10_080)
        XCTAssertEqual(try XCTUnwrap(weekly.elapsedFraction(now: now)), 5.0 / 7.0, accuracy: 0.01)
        XCTAssertNotNil(weekly.pace)
    }

    /// These providers do not say how long their window is. A guess would draw a tick in the wrong
    /// place and date an exhaustion that is not coming.
    func testAWindowOfUnknownLengthIsNotGuessed() throws {
        let unknown: [(Provider, String)] = [
            (.kiro, "usage-limits"), (.jetbrains, "jetbrains-quota"), (.minimax, "minimax-token-plan"),
            (.zai, "zai-tokens-limit"), (.openrouter, "openrouter-credits")
        ]
        for (provider, id) in unknown {
            let series = try CapacitySeriesID(provider: provider, providerWindowID: id, kind: .fixedReset, unit: .percent)
            XCTAssertNil(series.nominalDurationMinutes, id)
        }

        let reported = try CapacitySeriesID(provider: .codex, providerWindowID: "rolling", kind: .rolling, unit: .percent, durationMinutes: 42)
        XCTAssertEqual(reported.nominalDurationMinutes, 42, "a length the provider reported is kept")
    }

    // MARK: - VoiceOver

    func testRowAccessibilityLabelIncludesReset() throws {
        let short = try assessment(.claude, window: "five-hour", durationMinutes: 300, used: 58, resetInHours: 0.86)
        let long = try assessment(.claude, window: "seven-day", durationMinutes: 10_080, used: 24, resetInHours: 26)
        func label(_ language: TokenPilotLanguage) throws -> String {
            let row = try XCTUnwrap(board([short, long], enabled: [.claude], language: language).providers.first)
            return row.accessibilityLabel(name: "Claude Code", display: .remaining, language: language, now: now)
        }
        // "5h" and "51m" are read out as letters, so they are spelled out here.
        XCTAssertEqual(try label(.en), "Claude Code, 5 hours 42% left, Resets in 51 minutes, 7 days 76% left, Resets in 1 day, provider reported")
        XCTAssertEqual(try label(.ko), "Claude Code, 5시간 42% 남음, 51분 뒤 리셋, 7일 76% 남음, 1일 뒤 리셋, 공급자 보고")
        for language in [TokenPilotLanguage.ja, .zhHans, .zhHant] {
            let spoken = try label(language)
            XCTAssertNil(spoken.range(of: "[0-9][hdm]\\b", options: .regularExpression), spoken)
        }

        let old = try assessment(.claude, window: "five-hour", durationMinutes: 300, used: 58, resetInHours: 0.86, ageSeconds: 3_600)
        let stale = try XCTUnwrap(board([old], enabled: [.claude]).providers.first)
        XCTAssertTrue(stale.accessibilityLabel(name: "Claude Code", display: .used, language: .en, now: now).hasPrefix("Claude Code, stale, 5 hours 58% used"))
        let blank = ProviderSnapshot(provider: .claude, updatedAt: now)
        let empty = try XCTUnwrap(board([], snapshots: [blank], enabled: [.claude]).providers.first)
        XCTAssertEqual(empty.accessibilityLabel(name: "Claude Code", display: .remaining, language: .en, now: now), "Claude Code, No value")
    }

    func testHeroAccessibilityLabelStartsWithWhatItIsAbout() {
        let hero = window("5h", remaining: 18, resetInHours: 2, durationMinutes: 300, emptyInHours: 1)
        XCTAssertEqual(
            hero.accessibilityLabel(name: "Codex", display: .remaining, language: .en, now: now),
            "tightest limit, Codex 5 hours 18% left, Resets in 2 hours, provider reported, At this pace, empty in 1 hour (est.), Time left: 40%"
        )
    }

    // MARK: - Copy

    func testKoreanAndEnglishCoverTheSameKeys() {
        XCTAssertEqual(Set(LedgerL10n.ko.keys).symmetricDifference(LedgerL10n.en.keys), [])
    }

    func testKoreanAndEnglishTakeTheSameArguments() throws {
        try assertComplete(LedgerL10n.ko, .ko)
    }

    func testJapaneseTableIsComplete() throws {
        try assertComplete(LedgerL10n.ja, .ja)
    }

    func testChineseTablesAreComplete() throws {
        try assertComplete(LedgerL10n.zhHans, .zhHans)
        try assertComplete(LedgerL10n.zhHant, .zhHant)
        // Traditional follows its own terms; it is not the simplified table with the characters swapped.
        XCTAssertEqual(LedgerL10n.text("tab.menuBar", .zhHans), "菜单栏")
        XCTAssertEqual(LedgerL10n.text("tab.menuBar", .zhHant), "選單列")
    }

    /// A key nobody draws still costs a translation in every language.
    func testEveryLedgerKeyIsUsed() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?.allObjects as? [URL])
            .filter { $0.pathExtension == "swift" && $0.lastPathComponent != "LedgerText.swift" }
        let code = try files.map { try String(contentsOf: $0, encoding: .utf8) }.joined()
        for key in LedgerL10n.en.keys where !code.contains("\"\(key)\"") {
            // "tab.\(rawValue)" and "privacy.\(item)" are put together where they are drawn.
            let parts = key.split(separator: ".", maxSplits: 1).map(String.init)
            XCTAssertTrue(code.contains("\"\(parts[0]).\\("), "\(key) is not used")
            XCTAssertNotNil(code.range(of: "\"\(parts[1])\"|case [^:]*\\b\(parts[1])\\b", options: .regularExpression), "\(key) is not used")
        }
    }

    /// The same arguments are formatted into every language, so a `%@` facing a `%d` reads memory
    /// that is not a string.
    private func assertComplete(_ table: [String: String], _ language: TokenPilotLanguage, line: UInt = #line) throws {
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

        XCTAssertEqual(Set(table.keys).symmetricDifference(LedgerL10n.en.keys), [], line: line)
        for (key, english) in LedgerL10n.en {
            let text = try XCTUnwrap(table[key], key, line: line)
            XCTAssertFalse(text.trimmingCharacters(in: .whitespaces).isEmpty, key, line: line)
            XCTAssertEqual(arguments(text), arguments(english), key, line: line)
            // Numbered and unnumbered arguments in one string are undefined to printf.
            let numbered = specifier.matches(in: text, range: NSRange(text.startIndex..., in: text))
                .filter { Range($0.range(at: 2), in: text).map { text[$0] != "%" } ?? false }
                .map { $0.range(at: 1).location != NSNotFound }
            XCTAssertLessThanOrEqual(Set(numbered).count, 1, key, line: line)
            XCTAssertEqual(LedgerL10n.text(key, language), text, key, line: line)
        }
    }
}
