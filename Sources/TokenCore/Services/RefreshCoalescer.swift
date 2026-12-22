import Foundation

/// Runs one refresh pass at a time. Requests that arrive during a pass share the single pass that
/// follows it, because the running one may already be past what they were asking about.
@MainActor
public final class RefreshCoalescer {
    public private(set) var isRunning = false
    private var isQueued = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    public init() {}

    /// The timer and the popover only need a pass to happen, so while one runs they queue the next and
    /// return. A caller about to report the outcome passes `waiting` and returns after its own pass.
    public func run(waiting: Bool = false, _ pass: @MainActor () async -> Void) async {
        guard !isRunning else {
            isQueued = true
            if waiting { await withCheckedContinuation { waiters.append($0) } }
            return
        }
        isRunning = true
        repeat {
            isQueued = false
            // Only those who asked before this pass began; anyone later needs the next one.
            let answered = waiters
            waiters = []
            await pass()
            answered.forEach { $0.resume() }
        } while isQueued
        isRunning = false
    }
}
