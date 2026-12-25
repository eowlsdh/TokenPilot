import XCTest
@testable import TokenCore

/// `Int(_:)` stops the app when a `Double` does not fit, so one absurd number in an answer or a file would end
/// it at every refresh.
final class UnboundedNumberTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testConversionsHoldWhatDoesNotFit() {
        XCTAssertEqual(Int(bounded: 41.9), 41)
        XCTAssertEqual(Int(bounded: .nan), 0)
        XCTAssertEqual(Int(bounded: .infinity), Int(bounded: 1e300))
        XCTAssertEqual(Int(bounded: -1e300), -Int(bounded: 1e300))
        XCTAssertEqual(intValue(Int.max), Int(bounded: 1e300))
    }

    func testDatesNoCalendarCanShowAreDropped() {
        XCTAssertEqual(Date(epoch: 1_800_000_000), now)
        XCTAssertEqual(Date(epoch: 1_800_000_000_000), now)
        XCTAssertNil(Date(epoch: 1e300))
        XCTAssertNil(Date(epoch: -1e300))
        XCTAssertNil(Date(epoch: .nan))
        XCTAssertNil(dateValue(1e300))
    }

    func testProviderAnswersWithAbsurdNumbersAreRead() throws {
        let miniMax = MiniMaxTokenPlanParser().parse(Data(#"{"model_remains":[{"current_interval_remaining_percent":-1e300}]}"#.utf8))
        XCTAssertEqual(miniMax?.usedPercent, 100)

        let zai = ZAIQuotaParser().parse(Data(#"{"data":{"limits":[{"type":"TOKENS_LIMIT","percentage":1e300,"nextResetTime":1e300}]}}"#.utf8))
        XCTAssertEqual(zai?.usedPercent, 100)
        XCTAssertNil(try XCTUnwrap(zai).resetAt)

        let openCode = OpenCodeRateLimitObserver.parse(data: Data(#"{"usage":{"rolling":{"percent":1e300,"resetsAt":"1e300"}}}"#.utf8), now: now)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(openCode?.rolling).usedPercent, 100)
        XCTAssertNil(openCode?.rolling?.resetAt)

        let kiro = KiroUsageLimitsObserver.parse(Data(#"{"percent_used":1e300,"days_until_reset":1e300}"#.utf8), now: now)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(kiro).usedPercent, 100)
        let ratio = KiroUsageLimitsObserver.parse(Data(#"{"current_usage":1e300,"usage_limit":1e-300}"#.utf8), now: now)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(ratio).usedPercent, 100)
    }

    func testBrokenTokenCountsDoNotOverflowTheSums() {
        let event = UsageEvent(provider: .claude, inputTokens: .max, outputTokens: .max, cacheReadTokens: .max, source: "test")

        XCTAssertGreaterThan(event.totalTokens, 0)
        XCTAssertGreaterThan((0..<10_000).reduce(0) { sum, _ in sum + event.totalTokens }, 0)
    }
}
