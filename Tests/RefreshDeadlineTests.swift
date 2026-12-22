import XCTest
@testable import TokenCore

/// The refresh task group waits for every member. Before this guard existed one unreachable
/// provider (a URLRequest with the 60-second default timeout, or a probe that never answered)
/// held the whole pass open and `refreshInProgress` stayed true, so the app stopped refreshing.
final class RefreshDeadlineTests: XCTestCase {
    /// Sleeps until cancelled, like a URLSession request that is cancelled at the deadline.
    private struct HangingRefreshAdapter: ProviderRefreshAdapter {
        let provider: Provider
        let delay: UInt64

        func refresh(settings: AppSettings, now: Date) async -> ProviderRefreshResult {
            let started = Date()
            while Date().timeIntervalSince(started) < Double(delay) / 1_000_000_000, !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 20_000_000)
            }
            return ProviderRefreshResult(snapshot: ProviderSnapshot(provider: provider, updatedAt: now), observedAt: now)
        }
    }

    /// Never looks at cancellation, like `SecItemCopyMatching` waiting on a keychain prompt.
    private struct BlockedRefreshAdapter: ProviderRefreshAdapter {
        let provider: Provider
        let seconds: Double

        func refresh(settings: AppSettings, now: Date) async -> ProviderRefreshResult {
            Self.block(seconds)
            return ProviderRefreshResult(snapshot: ProviderSnapshot(provider: provider, updatedAt: now), observedAt: now)
        }

        private static func block(_ seconds: Double) {
            usleep(useconds_t(seconds * 1_000_000))
        }
    }

    private struct InstantRefreshAdapter: ProviderRefreshAdapter {
        let provider: Provider

        func refresh(settings: AppSettings, now: Date) async -> ProviderRefreshResult {
            let snapshot = ProviderSnapshot(provider: provider, updatedAt: now, todayTokens: 42)
            return ProviderRefreshResult(snapshot: snapshot, observedAt: now)
        }
    }

    func testOneHangingAdapterTimesOutWithoutHoldingTheWholeRefresh() async {
        let store = UsageStore(
            refreshAdapters: [
                HangingRefreshAdapter(provider: .claude, delay: 30_000_000_000),
                InstantRefreshAdapter(provider: .codex)
            ],
            adapterDeadlineSeconds: 0.3
        )
        let started = Date()
        let result = await store.refresh(settings: AppSettings())
        let elapsed = Date().timeIntervalSince(started)

        XCTAssertLessThan(elapsed, 5, "The hanging adapter must not hold the pass for its 30 seconds")
        XCTAssertTrue(result.snapshots.contains { $0.provider == .codex }, "Healthy providers still report")
        XCTAssertFalse(result.snapshots.contains { $0.provider == .claude })
        XCTAssertTrue(
            result.capacityErrors.contains { $0.provider == .claude && $0.code == "refreshTimeout" },
            "The timed-out provider is reported as an error instead of silently vanishing"
        )
    }

    /// The case above stops when it is cancelled. A keychain prompt nobody answers does not, and a
    /// task group waits for every child before it returns, so the deadline alone held the pass open
    /// for as long as the prompt stayed up.
    func testABlockedSynchronousAdapterDoesNotHoldTheRefresh() async {
        let store = UsageStore(
            refreshAdapters: [
                BlockedRefreshAdapter(provider: .claude, seconds: 3),
                InstantRefreshAdapter(provider: .codex)
            ],
            adapterDeadlineSeconds: 0.3
        )
        let started = Date()
        let result = await store.refresh(settings: AppSettings())
        let elapsed = Date().timeIntervalSince(started)

        XCTAssertLessThan(elapsed, 1.5, "a call that ignores cancellation must not outlive the deadline")
        XCTAssertTrue(result.snapshots.contains { $0.provider == .codex }, "Healthy providers still report")
        XCTAssertTrue(result.capacityErrors.contains { $0.provider == .claude && $0.code == "refreshTimeout" })
    }

    /// Cancelling the pass reaches the adapter but must not count as its deadline: "too slow" would be
    /// a wrong thing to say about a provider nobody waited for.
    func testCancellingTheRefreshIsNotReportedAsATimeout() async {
        let store = UsageStore(
            refreshAdapters: [HangingRefreshAdapter(provider: .claude, delay: 30_000_000_000)],
            adapterDeadlineSeconds: 10
        )
        let refresh = Task { await store.refresh(settings: AppSettings()) }
        try? await Task.sleep(nanoseconds: 200_000_000)
        let started = Date()
        refresh.cancel()
        let codes = await refresh.value.capacityErrors.map(\.code)

        XCTAssertLessThan(Date().timeIntervalSince(started), 2)
        XCTAssertEqual(codes, ["refreshCancelled"])
    }

    func testBoundedRequestTimeoutNeverInheritsTheSixtySecondDefault() {
        let defaultRequest = URLRequest(url: URL(string: "https://example.com/usage")!)
        XCTAssertEqual(defaultRequest.timeoutInterval, 60, "Foundation's default is the hazard this guards")

        let bounded = TokenPilotHTTPSession.bounded(defaultRequest)
        XCTAssertEqual(bounded.timeoutInterval, TokenPilotHTTPSession.defaultTimeoutSeconds)
        XCTAssertLessThanOrEqual(bounded.timeoutInterval, 10)

        var shortRequest = URLRequest(url: URL(string: "https://example.com/usage")!)
        shortRequest.timeoutInterval = 3
        XCTAssertEqual(TokenPilotHTTPSession.bounded(shortRequest).timeoutInterval, 3, "A shorter explicit timeout is preserved")
    }

    func testBoundedSessionDisablesCookiesAndSetsBothTimeouts() {
        let session = TokenPilotHTTPSession.make(timeoutSeconds: 4)
        XCTAssertEqual(session.configuration.timeoutIntervalForRequest, 4)
        XCTAssertEqual(session.configuration.timeoutIntervalForResource, 8)
        XCTAssertFalse(session.configuration.waitsForConnectivity)
        XCTAssertEqual(session.configuration.httpCookieAcceptPolicy, .never)
    }
}
