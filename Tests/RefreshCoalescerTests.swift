import XCTest
@testable import TokenCore

/// "Check connection" refreshes and then reports what the refresh found. When a pass was already
/// running it came back at once, and reported the refusal the user had just asked to retry.
@MainActor
final class RefreshCoalescerTests: XCTestCase {
    private var log: [String] = []
    private var gates: [CheckedContinuation<Void, Never>] = []
    private var passes = 0

    /// A pass that stays open until `finishPass()`.
    private func pass() async {
        passes += 1
        let number = passes
        log.append("start \(number)")
        await withCheckedContinuation { gates.append($0) }
        log.append("end \(number)")
    }

    private func finishPass() async {
        await settle(until: { !self.gates.isEmpty })
        gates.removeFirst().resume()
    }

    private func settle(until condition: () -> Bool) async {
        for _ in 0..<1_000 where !condition() { await Task.yield() }
        XCTAssertTrue(condition(), "never settled: \(log)")
    }

    func testAWaitingCallerReturnsAfterThePassItAskedFor() async {
        let refreshes = RefreshCoalescer()
        let timer = Task { await refreshes.run { await self.pass() } }
        await settle(until: { log == ["start 1"] })

        let check = Task {
            await refreshes.run(waiting: true) { await self.pass() }
            log.append("check returned")
        }
        await finishPass()
        await finishPass()
        await timer.value
        await check.value
        XCTAssertEqual(log, ["start 1", "end 1", "start 2", "end 2", "check returned"])
        XCTAssertFalse(refreshes.isRunning)
    }

    func testARequestDuringTheQueuedPassGetsAnother() async {
        let refreshes = RefreshCoalescer()
        let timer = Task { await refreshes.run { await self.pass() } }
        await settle(until: { log == ["start 1"] })
        let first = Task {
            await refreshes.run(waiting: true) { await self.pass() }
            log.append("first returned")
        }
        await finishPass()
        await settle(until: { log.last == "start 2" })
        let second = Task {
            await refreshes.run(waiting: true) { await self.pass() }
            log.append("second returned")
        }
        await finishPass()
        await settle(until: { log.contains("start 3") && log.contains("first returned") })
        XCTAssertFalse(log.contains("second returned"), "it asked during pass 2, which could not answer it")
        await finishPass()
        await timer.value
        await first.value
        await second.value
        XCTAssertEqual(passes, 3)
        XCTAssertEqual(log.last, "second returned")
    }

    /// A settings change cancels the refresh the previous one started. The pass queued behind it ran in
    /// that cancelled task, so every provider answered "cancelled" and the change was never applied.
    func testAQueuedPassSurvivesTheFirstCallersCancellation() async {
        let refreshes = RefreshCoalescer()
        var cancelled: [Bool] = []
        let first = Task {
            await refreshes.run {
                await self.pass()
                cancelled.append(Task.isCancelled)
            }
        }
        await settle(until: { log == ["start 1"] })
        await refreshes.run { await self.pass() }
        first.cancel()
        await finishPass()
        await finishPass()
        await first.value
        XCTAssertEqual(cancelled, [true, false])
    }

    func testOtherCallersDoNotWaitAndShareOnePass() async {
        let refreshes = RefreshCoalescer()
        let timer = Task { await refreshes.run { await self.pass() } }
        await settle(until: { log == ["start 1"] })

        for _ in 0..<3 { await refreshes.run { await self.pass() } }
        XCTAssertEqual(log, ["start 1"], "queued, not run, and nobody was held up")
        await finishPass()
        await finishPass()
        await timer.value
        XCTAssertEqual(passes, 2)
    }
}
