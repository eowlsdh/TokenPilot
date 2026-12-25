import XCTest
@testable import TokenCore

/// A failed age range request puts its window up again, but not more than once a day.
@MainActor
final class AgeSignalRetryTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// One launch: a new check, the same saved settings, the clock `seconds` after the start.
    private func launch(_ defaults: UserDefaults, after seconds: TimeInterval, _ source: RetrySource) async -> AgeSignal? {
        let time = start.addingTimeInterval(seconds)
        return await AgeSignalCheck(defaults: defaults, now: { time }).run(source)
    }

    func testARelaunchWithinADayDoesNotAskAgain() async {
        let defaults = makeTestDefaults("AgeRetrySoon")
        let source = RetrySource(signals: [nil])

        _ = await launch(defaults, after: 0, source)
        let right = await launch(defaults, after: 0, source)
        let almost = await launch(defaults, after: 86_399, source)

        XCTAssertEqual([right, almost], [.unavailable, .unavailable])
        XCTAssertEqual(source.requests, 1)
        // Skipped launches must not push the day forward.
        XCTAssertEqual(defaults.object(forKey: AgeSignalCheck.attemptedKey) as? Date, start)
    }

    func testADayLaterItAsksOnce() async {
        let defaults = makeTestDefaults("AgeRetryNextDay")
        let source = RetrySource(signals: [nil])

        _ = await launch(defaults, after: 0, source)
        _ = await launch(defaults, after: 86_400, source)
        _ = await launch(defaults, after: 86_401, source)

        XCTAssertEqual(source.requests, 2)
    }

    func testASavedTimeInTheFutureDoesNotBlock() async {
        let defaults = makeTestDefaults("AgeRetryClock")
        defaults.set(start.addingTimeInterval(1), forKey: AgeSignalCheck.attemptedKey)
        let source = RetrySource(signals: [.adult])

        let signal = await launch(defaults, after: 0, source)

        XCTAssertEqual(signal, .adult)
        XCTAssertEqual(source.requests, 1)
    }

    func testAnAnswerAfterAFailureClearsTheTime() async {
        let defaults = makeTestDefaults("AgeRetryAnswered")
        let source = RetrySource(signals: [nil, .declined])

        _ = await launch(defaults, after: 0, source)
        let answered = await launch(defaults, after: 86_400, source)
        let later = await launch(defaults, after: 200_000, source)

        XCTAssertEqual(answered, .declined)
        XCTAssertNil(later)
        XCTAssertEqual(source.requests, 2)
        XCTAssertEqual(Array(defaults.dictionaryRepresentation().keys), [AgeSignalCheck.answeredKey])
    }

    /// The app can be quit while the window is up, and the request then never returns.
    func testTheTimeIsSavedBeforeTheWindowShows() async {
        let defaults = makeTestDefaults("AgeRetryBeforeWindow")
        let source = RetrySource(signals: [.adult])
        var savedDuringRequest: Date?
        source.whileShowing = { savedDuringRequest = defaults.object(forKey: AgeSignalCheck.attemptedKey) as? Date }

        _ = await launch(defaults, after: 0, source)

        XCTAssertEqual(savedDuringRequest, start)
    }
}

@MainActor
private final class RetrySource: AgeSignalSource {
    private var signals: [AgeSignal?]
    private(set) var requests = 0
    var whileShowing: () -> Void = {}

    /// One entry per request; the last one repeats.
    init(signals: [AgeSignal?]) {
        self.signals = signals
    }

    func requirement() async -> AgeSignalRequirement { .required }

    func requestSignal() async -> AgeSignal? {
        requests += 1
        whileShowing()
        return signals.count > 1 ? signals.removeFirst() : signals.first ?? nil
    }
}
