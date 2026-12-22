import os
import XCTest
@testable import TokenCore

/// The refresh task group waits for every member. Before this guard existed one unreachable
/// provider (a URLRequest with the 60-second default timeout, or a probe that never answered)
/// held the whole pass open, so the app stopped refreshing.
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

    /// Blocks every call until the test lets one through, and counts how often it was started.
    private final class GatedRefreshAdapter: ProviderRefreshAdapter {
        let provider: Provider
        private let gate = DispatchSemaphore(value: 0)
        private let started = OSAllocatedUnfairLock(initialState: 0)
        var startCount: Int { started.withLock { $0 } }

        init(provider: Provider) {
            self.provider = provider
        }

        func open(times: Int) {
            for _ in 0..<times { gate.signal() }
        }

        func refresh(settings: AppSettings, now: Date) async -> ProviderRefreshResult {
            started.withLock { $0 += 1 }
            waitForGate()
            return ProviderRefreshResult(snapshot: ProviderSnapshot(provider: provider, updatedAt: now), observedAt: now)
        }

        private func waitForGate() {
            gate.wait()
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
            result.capacityErrors.contains { $0.provider == .claude && $0.code == "refreshTimeout" && $0.category == .timeout },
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

    /// Returning at the deadline leaves the blocked call running. Starting another on every refresh
    /// parks one more thread each time: after about ten, the concurrency pool is full and nothing in
    /// the app runs, the deadline included. It also runs an adapter alongside its own late copy.
    func testAStillBlockedAdapterIsNotStartedAgain() async {
        let blocked = GatedRefreshAdapter(provider: .claude)
        let store = UsageStore(
            refreshAdapters: [blocked, InstantRefreshAdapter(provider: .codex)],
            adapterDeadlineSeconds: 0.2
        )
        // Whatever fails below, no thread stays parked behind the test.
        defer { blocked.open(times: 100) }

        _ = await store.refresh(settings: AppSettings())
        let whileBlocked = await store.refresh(settings: AppSettings())

        XCTAssertEqual(blocked.startCount, 1, "the call from the first refresh has not returned yet")
        XCTAssertTrue(whileBlocked.capacityErrors.contains { $0.provider == .claude && $0.code == "refreshTimeout" })
        XCTAssertTrue(whileBlocked.snapshots.contains { $0.provider == .codex }, "Healthy providers still report")

        // Enough permits for every call below, so a regression fails here instead of hanging the run.
        blocked.open(times: 100)
        var recovered = false
        for _ in 0..<50 where !recovered {
            try? await Task.sleep(nanoseconds: 20_000_000)
            recovered = await store.refresh(settings: AppSettings()).snapshots.contains { $0.provider == .claude }
        }
        XCTAssertTrue(recovered, "a provider that was slow once must come back when its call returns")
        XCTAssertEqual(blocked.startCount, 2)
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

    /// The same for a call that never looks at cancellation, such as a keychain read behind a prompt.
    func testCancellingABlockedAdapterIsNotReportedAsATimeout() async {
        let blocked = GatedRefreshAdapter(provider: .claude)
        defer { blocked.open(times: 100) }
        let store = UsageStore(refreshAdapters: [blocked], adapterDeadlineSeconds: 1)
        let refresh = Task { await store.refresh(settings: AppSettings()) }
        for _ in 0..<100 where blocked.startCount == 0 { try? await Task.sleep(nanoseconds: 5_000_000) }
        XCTAssertEqual(blocked.startCount, 1)
        refresh.cancel()
        let codes = await refresh.value.capacityErrors.map(\.code)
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
