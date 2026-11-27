import Foundation
import os

struct CodexParsedUsageEvent: Sendable {
    var dedupeKey: String
    var event: UsageEvent
}

struct CodexRateLimitSnapshot: Sendable {
    var timestamp: Date
    var fiveHour: LimitWindow?
    var weekly: LimitWindow?
}

struct CodexSessionParseResult: Sendable {
    var usageEvents: [CodexParsedUsageEvent] = []
    var latestRateLimits: CodexRateLimitSnapshot?
    var latestModel: String?
}

struct CodexTokenUsage: Equatable, Sendable {
    var input: Int
    var output: Int
    var cached: Int
    var reasoning: Int
    var total: Int?

    init(_ dictionary: [String: Any]) {
        input = intValue(dictionary["input_tokens"] ?? dictionary["inputTokens"] ?? dictionary["prompt_tokens"]) ?? 0
        output = intValue(dictionary["output_tokens"] ?? dictionary["outputTokens"] ?? dictionary["completion_tokens"]) ?? 0
        cached = intValue(dictionary["cached_input_tokens"] ?? dictionary["cache_read_tokens"] ?? dictionary["cached_tokens"]) ?? 0
        reasoning = intValue(dictionary["reasoning_output_tokens"] ?? dictionary["reasoning_tokens"]) ?? 0
        total = intValue(dictionary["total_tokens"] ?? dictionary["totalTokens"])
    }

    private init(input: Int, output: Int, cached: Int, reasoning: Int, total: Int?) {
        self.input = max(input, 0)
        self.output = max(output, 0)
        self.cached = max(cached, 0)
        self.reasoning = max(reasoning, 0)
        self.total = total.map { max($0, 0) }
    }

    var totalTokens: Int {
        if let total { return total }
        return input + output + cached + reasoning
    }

    func delta(from previous: CodexTokenUsage) -> CodexTokenUsage? {
        let inputDelta = input - previous.input
        let outputDelta = output - previous.output
        let cachedDelta = cached - previous.cached
        let reasoningDelta = reasoning - previous.reasoning
        let totalDelta = total.flatMap { current in previous.total.map { current - $0 } }
        guard inputDelta >= 0, outputDelta >= 0, cachedDelta >= 0, reasoningDelta >= 0 else { return nil }
        if let totalDelta, totalDelta < 0 { return nil }
        return CodexTokenUsage(input: inputDelta, output: outputDelta, cached: cachedDelta, reasoning: reasoningDelta, total: totalDelta)
    }
}

/// Reads Codex session JSONL logs incrementally across refreshes, keeping cumulative
/// `total_token_usage` baselines, dedupe keys, and latest rate-limit windows per file.
final class CodexIncrementalSessionReader: @unchecked Sendable {
    private struct FileState {
        var inode: UInt64
        var offset: UInt64
        var currentModel: String?
        var previousTotalUsage: CodexTokenUsage?
        var parsedEvents: [CodexParsedUsageEvent]
        var emittedKeys: Set<String>
        var latestRateLimits: CodexRateLimitSnapshot?
        var latestModel: String?
    }

    private let lock = OSAllocatedUnfairLock()
    private var states: [URL: FileState] = [:]
    private let tokenCountFragment = Data(#""token_count""#.utf8)
    private let turnContextFragment = Data(#""turn_context""#.utf8)
    private let maxLineBytes: Int

    init(maxLineBytes: Int = 2 * 1_024 * 1_024) {
        self.maxLineBytes = maxLineBytes
    }

    func retainOnly(_ files: Set<URL>) {
        lock.withLock {
            states = states.filter { files.contains($0.key) }
        }
    }

    func parsed(
        file: URL,
        largeFileFullScanLimitBytes: UInt64,
        largeFileTailBytes: UInt64,
        retentionCutoff: Date,
        now: Date,
        parseLine: (_ line: String, _ currentModel: inout String?, _ previousTotalUsage: inout CodexTokenUsage?, _ emittedKeys: inout Set<String>, _ latestRateLimits: inout CodexRateLimitSnapshot?, _ latestModel: inout String?) -> CodexParsedUsageEvent?
    ) -> CodexSessionParseResult {
        let attributes = (try? FileManager.default.attributesOfItem(atPath: file.path)) ?? [:]
        let size = (attributes[.size] as? NSNumber)?.uint64Value ?? 0
        let inode = (attributes[.systemFileNumber] as? NSNumber)?.uint64Value ?? 0

        var state = lock.withLock { states[file] }
            ?? FileState(
                inode: inode,
                offset: 0,
                currentModel: nil,
                previousTotalUsage: nil,
                parsedEvents: [],
                emittedKeys: [],
                latestRateLimits: nil,
                latestModel: nil
            )

        if size < state.offset || inode != state.inode {
            state = FileState(
                inode: inode,
                offset: 0,
                currentModel: nil,
                previousTotalUsage: nil,
                parsedEvents: [],
                emittedKeys: [],
                latestRateLimits: nil,
                latestModel: nil
            )
        }

        if state.offset == 0, size > largeFileFullScanLimitBytes, size > largeFileTailBytes {
            state.offset = size - largeFileTailBytes
        }

        if size > state.offset, let handle = try? FileHandle(forReadingFrom: file) {
            defer { try? handle.close() }
            state.offset = readCompleteLines(
                from: handle,
                fileSize: size,
                startingAt: state.offset
            ) { line in
                if let parsed = parseLine(
                    line,
                    &state.currentModel,
                    &state.previousTotalUsage,
                    &state.emittedKeys,
                    &state.latestRateLimits,
                    &state.latestModel
                ) {
                    state.parsedEvents.append(parsed)
                }
            }
        }

        state.parsedEvents.removeAll { $0.event.timestamp < retentionCutoff || $0.event.timestamp > now.addingTimeInterval(60) }
        let settled = state
        lock.withLock { states[file] = settled }

        let activeFiveHour: LimitWindow?
        if let resetAt = settled.latestRateLimits?.fiveHour?.resetAt, resetAt <= now {
            activeFiveHour = nil
        } else {
            activeFiveHour = settled.latestRateLimits?.fiveHour
        }
        let activeWeekly: LimitWindow?
        if let resetAt = settled.latestRateLimits?.weekly?.resetAt, resetAt <= now {
            activeWeekly = nil
        } else {
            activeWeekly = settled.latestRateLimits?.weekly
        }
        let activeRateLimits: CodexRateLimitSnapshot?
        if let existing = settled.latestRateLimits, (activeFiveHour != nil || activeWeekly != nil) {
            activeRateLimits = CodexRateLimitSnapshot(
                timestamp: existing.timestamp,
                fiveHour: activeFiveHour,
                weekly: activeWeekly
            )
        } else {
            activeRateLimits = nil
        }

        return CodexSessionParseResult(
            usageEvents: settled.parsedEvents,
            latestRateLimits: activeRateLimits,
            latestModel: settled.latestModel
        )
    }

    private func readCompleteLines(
        from handle: FileHandle,
        fileSize: UInt64,
        startingAt offset: UInt64,
        _ handleLine: (String) -> Void
    ) -> UInt64 {
        var dropFirstPartialLine = false
        if offset > 0, offset < fileSize {
            try? handle.seek(toOffset: offset - 1)
            if let previous = try? handle.read(upToCount: 1), let lastByte = previous.first {
                dropFirstPartialLine = lastByte != 0x0A
            }
        }
        guard (try? handle.seek(toOffset: offset)) != nil else { return offset }

        let newline = UInt8(ascii: "\n")
        var consumed = offset
        var buffer = Data()

        while let chunk = try? handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            buffer.append(chunk)
            var lineStart = buffer.startIndex
            while let newlineIndex = buffer[lineStart...].firstIndex(of: newline) {
                let lineSlice = buffer[lineStart..<newlineIndex]
                if dropFirstPartialLine {
                    dropFirstPartialLine = false
                } else if lineSlice.count <= maxLineBytes,
                          shouldDecode(lineSlice),
                          let text = String(data: lineSlice, encoding: .utf8) {
                    handleLine(text)
                }
                consumed += UInt64(newlineIndex - lineStart + 1)
                lineStart = buffer.index(after: newlineIndex)
            }
            buffer = Data(buffer[lineStart...])
            if buffer.count > maxLineBytes {
                consumed += UInt64(buffer.count)
                buffer.removeAll(keepingCapacity: true)
                dropFirstPartialLine = true
            }
        }

        if !buffer.isEmpty,
           !dropFirstPartialLine,
           buffer.count <= maxLineBytes,
           (try? JSONSerialization.jsonObject(with: buffer)) != nil {
            if shouldDecode(buffer), let text = String(data: buffer, encoding: .utf8) {
                handleLine(text)
            }
            consumed += UInt64(buffer.count)
        }

        return consumed
    }

    private func shouldDecode(_ data: Data) -> Bool {
        data.range(of: tokenCountFragment) != nil || data.range(of: turnContextFragment) != nil
    }
}
