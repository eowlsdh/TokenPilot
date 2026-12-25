import Foundation
import Dispatch
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

private func tokenPilotBoundedTextContents(of file: URL, maxBytes: UInt64 = 4 * 1_024 * 1_024) throws -> String {
    let handle = try FileHandle(forReadingFrom: file)
    defer { try? handle.close() }

    let size = tokenPilotFileByteSize(file)
    let start = size > maxBytes ? size - maxBytes : 0
    if start > 0 {
        try handle.seek(toOffset: start)
    }
    let data = try handle.readToEnd() ?? Data()
    let text = String(data: data, encoding: .utf8) ?? ""
    guard start > 0, let newlineIndex = text.firstIndex(of: "\n") else {
        return text
    }
    return String(text[text.index(after: newlineIndex)...])
}

private func tokenPilotFileByteSize(_ file: URL) -> UInt64 {
    guard let size = try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? NSNumber else { return 0 }
    return size.uint64Value
}

public protocol CodexWebUsageHTTPClient: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

public struct URLSessionCodexWebUsageHTTPClient: CodexWebUsageHTTPClient {
    public init() {}

    public func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await TokenPilotHTTPSession.shared.data(for: TokenPilotHTTPSession.bounded(request))
        guard let httpResponse = response as? HTTPURLResponse else {
            throw CodexWebUsageError.invalidHTTPResponse
        }
        return (data, httpResponse)
    }
}

public enum CodexWebUsageError: Error, Sendable {
    case invalidHTTPResponse
}

public protocol CodexAppServerRateLimitClient: Sendable {
    func readRateLimits() async throws -> Data
}

public enum CodexAppServerRateLimitError: Error, Sendable {
    case launchFailed
    case executableNotTrusted
    case timeout
    case noResponse
    case malformedResponse
    case outputLimitExceeded
    case cancelled
}

public struct CodexAppServerRateLimitProcessClient: CodexAppServerRateLimitClient, Sendable {
    private static let maxStreamBytes = 1_024 * 1_024
    private static let maxLineBytes = 256 * 1_024

    private let codexExecutablePath: String
    private let environment: [String: String]
    private let timeoutSeconds: TimeInterval
    private let clientName: String
    private let clientTitle: String
    private let clientVersion: String

    public init(
        codexExecutablePath: String? = nil,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        timeoutSeconds: TimeInterval = 8,
        clientName: String = "tokenpilot",
        clientTitle: String = "TokenPilot",
        clientVersion: String = "1.0"
    ) {
        self.environment = environment
        self.codexExecutablePath = codexExecutablePath
            ?? environment["TOKENPILOT_CODEX_PATH"]
            ?? environment["CODEX_CLI_PATH"]
            ?? "codex"
        self.timeoutSeconds = max(timeoutSeconds, 1)
        self.clientName = clientName
        self.clientTitle = clientTitle
        self.clientVersion = clientVersion
    }

    public func readRateLimits() async throws -> Data {
        try Task.checkCancellation()
        let terminationBox = ProcessTerminationBox()
        return try await withTaskCancellationHandler {
            let task = Task.detached(priority: .utility) {
                try Self.runAppServerAndReadRateLimits(
                    codexExecutablePath: codexExecutablePath,
                    environment: environment,
                    timeoutSeconds: timeoutSeconds,
                    clientName: clientName,
                    clientTitle: clientTitle,
                    clientVersion: clientVersion,
                    terminationBox: terminationBox
                )
            }
            do {
                let data = try await task.value
                try Task.checkCancellation()
                return data
            } catch is CancellationError {
                terminationBox.cancel()
                _ = await task.result
                throw CodexAppServerRateLimitError.cancelled
            }
        } onCancel: {
            terminationBox.cancel()
        }
    }

    internal static func makeRequestLinesForTesting(clientName: String, clientTitle: String, clientVersion: String) -> [String] {
        makeRequestLines(clientName: clientName, clientTitle: clientTitle, clientVersion: clientVersion)
    }

    private static func makeRequestLines(clientName: String, clientTitle: String, clientVersion: String) -> [String] {
        let initialize: [String: Any] = [
            "id": 1,
            "method": "initialize",
            "params": [
                "clientInfo": [
                    "name": clientName,
                    "title": clientTitle,
                    "version": clientVersion
                ],
                "capabilities": [
                    "experimentalApi": true
                ]
            ]
        ]
        let initialized: [String: Any] = [
            "method": "initialized",
            "params": [:]
        ]
        let read: [String: Any] = [
            "id": 2,
            "method": "account/rateLimits/read",
            "params": [:]
        ]
        return [initialize, initialized, read].compactMap { object in
            guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
                  let str = String(data: data, encoding: .utf8) else {
                return nil
            }
            return str
        }
    }

    private static func runAppServerAndReadRateLimits(
        codexExecutablePath: String,
        environment: [String: String],
        timeoutSeconds: TimeInterval,
        clientName: String,
        clientTitle: String,
        clientVersion: String,
        terminationBox: ProcessTerminationBox
    ) throws -> Data {
        let process = Process()
        let executableURL = try resolveExecutable(command: codexExecutablePath, environment: environment)
        process.executableURL = executableURL
        process.arguments = ["app-server"]
        process.environment = allowedEnvironment(environment)

        let stdinPipe = Pipe()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardInput = stdinPipe
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        let collector = ResponseCollector(maxStreamBytes: maxStreamBytes, maxLineBytes: maxLineBytes)
        terminationBox.setCollector(collector)
        terminationBox.setProcess(process)

        stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            collector.appendStdout(data)
        }
        stderrPipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            collector.appendStderr(data)
        }

        do {
            try process.run()
        } catch {
            stdoutPipe.fileHandleForReading.readabilityHandler = nil
            stderrPipe.fileHandleForReading.readabilityHandler = nil
            terminationBox.clear()
            throw CodexAppServerRateLimitError.launchFailed
        }

        defer {
            stdoutPipe.fileHandleForReading.readabilityHandler = nil
            stderrPipe.fileHandleForReading.readabilityHandler = nil
            try? stdinPipe.fileHandleForWriting.close()
            terminationBox.terminate()
            terminationBox.clear()
        }

        let requestLines = makeRequestLines(clientName: clientName, clientTitle: clientTitle, clientVersion: clientVersion)
        guard requestLines.count == 3 else { throw CodexAppServerRateLimitError.malformedResponse }
        let deadline = DispatchTime.now() + .milliseconds(Int(timeoutSeconds * 1_000))

        try terminationBox.checkCancellation()
        try writeJSONLine(requestLines[0], to: stdinPipe.fileHandleForWriting)
        guard try collector.waitForResponse(id: 1, deadline: deadline) != nil else {
            throw CodexAppServerRateLimitError.timeout
        }

        try terminationBox.checkCancellation()
        try writeJSONLine(requestLines[1], to: stdinPipe.fileHandleForWriting)
        try writeJSONLine(requestLines[2], to: stdinPipe.fileHandleForWriting)
        try terminationBox.checkCancellation()
        guard let finalResponse = try collector.waitForResponse(id: 2, deadline: deadline) else {
            throw CodexAppServerRateLimitError.timeout
        }
        return finalResponse
    }

    private static func writeJSONLine(_ line: String, to handle: FileHandle) throws {
        guard let data = (line + "\n").data(using: .utf8) else {
            throw CodexAppServerRateLimitError.malformedResponse
        }
        handle.write(data)
    }

    private static func resolveExecutable(command: String, environment: [String: String]) throws -> URL {
        guard let url = CLIExecutableResolver.resolve(command: command, environment: environment) else {
            throw CodexAppServerRateLimitError.executableNotTrusted
        }
        return url
    }

    private static func allowedEnvironment(_ environment: [String: String]) -> [String: String] {
        ["HOME", "PATH", "LANG", "LC_CTYPE"].reduce(into: [:]) { result, key in
            if let value = environment[key] {
                result[key] = value
            }
        }
    }

    private static func terminateProcessIfNeeded(_ process: Process, graceSeconds: TimeInterval = 0.25) {
        guard process.isRunning else { return }
        process.terminate()

        let deadline = Date().addingTimeInterval(max(graceSeconds, 0.05))
        while process.isRunning && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.01)
        }

        guard process.isRunning else { return }
        forceKill(process)
        process.waitUntilExit()
    }

    private static func forceKill(_ process: Process) {
        #if canImport(Darwin)
        Darwin.kill(process.processIdentifier, SIGKILL)
        #elseif canImport(Glibc)
        Glibc.kill(process.processIdentifier, SIGKILL)
        #else
        process.interrupt()
        #endif
    }

    private final class ProcessTerminationBox: @unchecked Sendable {
        private let lock = NSLock()
        private var process: Process?
        private var collector: ResponseCollector?
        private var cancellationRequested = false
        private var terminationStarted = false

        func setCollector(_ collector: ResponseCollector) {
            lock.lock()
            self.collector = collector
            let shouldCancel = cancellationRequested
            lock.unlock()
            if shouldCancel {
                collector.cancel()
            }
        }

        func setProcess(_ process: Process) {
            lock.lock()
            self.process = process
            lock.unlock()
        }

        func checkCancellation() throws {
            lock.lock()
            let cancelled = cancellationRequested
            lock.unlock()
            if cancelled {
                throw CodexAppServerRateLimitError.cancelled
            }
        }

        func cancel() {
            let current: Process?
            let currentCollector: ResponseCollector?
            lock.lock()
            cancellationRequested = true
            currentCollector = collector
            if !terminationStarted, let process, process.isRunning {
                terminationStarted = true
                current = process
            } else {
                current = nil
            }
            lock.unlock()

            currentCollector?.cancel()
            if let current {
                CodexAppServerRateLimitProcessClient.terminateProcessIfNeeded(current)
            }
        }

        func terminate() {
            let current: Process?
            lock.lock()
            if terminationStarted {
                current = nil
            } else {
                terminationStarted = true
                current = process
            }
            lock.unlock()
            if let current {
                CodexAppServerRateLimitProcessClient.terminateProcessIfNeeded(current)
            }
        }

        func clear() {
            lock.lock()
            process = nil
            collector = nil
            lock.unlock()
        }
    }

    private final class ResponseCollector: @unchecked Sendable {
        private let lock = NSLock()
        private let semaphore = DispatchSemaphore(value: 0)
        private let maxStreamBytes: Int
        private let maxLineBytes: Int
        private var stdoutBytes = 0
        private var stderrBytes = 0
        private var buffer = Data()
        private var responses: [Int: Data] = [:]
        private var failure: CodexAppServerRateLimitError?

        init(maxStreamBytes: Int, maxLineBytes: Int) {
            self.maxStreamBytes = maxStreamBytes
            self.maxLineBytes = maxLineBytes
        }

        func appendStdout(_ data: Data) {
            lock.lock()
            defer { lock.unlock() }
            guard failure == nil else { return }
            stdoutBytes += data.count
            guard stdoutBytes <= maxStreamBytes else {
                failLocked(.outputLimitExceeded)
                return
            }
            buffer.append(data)
            guard buffer.count <= maxLineBytes else {
                failLocked(.outputLimitExceeded)
                return
            }
            let newline = Data([0x0A])
            while let range = buffer.firstRange(of: newline) {
                let line = Data(buffer[..<range.lowerBound])
                buffer.removeSubrange(..<range.upperBound)
                if line.count > maxLineBytes {
                    failLocked(.outputLimitExceeded)
                    return
                }
                if let id = CodexAppServerRateLimitProcessClient.responseID(line) {
                    responses[id] = line
                    semaphore.signal()
                } else if CodexAppServerRateLimitProcessClient.isNotification(line) {
                    continue
                } else if CodexAppServerRateLimitProcessClient.looksLikeJSON(line) {
                    failLocked(.malformedResponse)
                    return
                }
            }
        }

        func appendStderr(_ data: Data) {
            lock.lock()
            defer { lock.unlock() }
            guard failure == nil else { return }
            stderrBytes += data.count
            if stderrBytes > maxStreamBytes {
                failLocked(.outputLimitExceeded)
            }
        }

        func waitForResponse(id: Int, deadline: DispatchTime) throws -> Data? {
            while true {
                lock.lock()
                if let failure {
                    lock.unlock()
                    throw failure
                }
                if let response = responses[id] {
                    lock.unlock()
                    return response
                }
                lock.unlock()
                if semaphore.wait(timeout: deadline) != .success {
                    lock.lock()
                    let failure = self.failure
                    lock.unlock()
                    if let failure { throw failure }
                    return nil
                }
            }
        }

        func cancel() {
            lock.lock()
            defer { lock.unlock() }
            failLocked(.cancelled)
        }

        private func failLocked(_ error: CodexAppServerRateLimitError) {
            guard failure == nil else { return }
            failure = error
            semaphore.signal()
        }
    }

    private static func responseID(_ data: Data) -> Int? {
        let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty,
              let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any] else { return nil }
        return intValue(object["id"])
    }

    private static func isNotification(_ data: Data) -> Bool {
        let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty,
              let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
              object["id"] == nil,
              let method = object["method"] as? String else {
            return false
        }
        return !method.isEmpty
    }

    private static func looksLikeJSON(_ data: Data) -> Bool {
        let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return text.hasPrefix("{") || text.hasPrefix("[")
    }
}

// MARK: - Claude Statusline Adapter

/// One usage-bearing line of a Claude Code session, as the incremental reader keeps it.
struct ClaudeJSONLLine: Sendable {
    let dedupeKeys: [String]
    let event: UsageEvent
}

public final class ClaudeStatuslineAdapter: ProviderAdapter, Sendable {
    public let provider: Provider = .claude
    private let overrideFileURL: URL?
    private let connectedFileURL: URL
    private let fallbackProjectRoots: [URL]?
    private let staleThreshold: TimeInterval
    private let makeUsageProbe: (@Sendable () -> ClaudeOAuthUsageProbe)?
    /// Session files are read once and then only for what was appended — see `IncrementalJSONLReader`.
    private let jsonlReader = IncrementalJSONLReader<ClaudeJSONLLine>(requiredFragment: "\"usage\"")

    public init(fileURL: URL? = nil, connectedFileURL: URL = ClaudeLimitCapture.defaultFileURL, fallbackProjectRoots: [URL]? = nil, staleThreshold: TimeInterval = 300, makeUsageProbe: (@Sendable () -> ClaudeOAuthUsageProbe)? = nil) {
        self.overrideFileURL = fileURL
        self.connectedFileURL = connectedFileURL
        self.fallbackProjectRoots = fallbackProjectRoots
        self.staleThreshold = staleThreshold
        self.makeUsageProbe = makeUsageProbe
    }

    public func snapshot(settings: AppSettings) async -> ProviderSnapshot {
        guard settings.claudeEnabled else {
            return ProviderSnapshot(provider: .claude, confidence: .low, statusMessage: "Disabled")
        }

        let fileURL = overrideFileURL ?? URL(fileURLWithPath: expandTilde(settings.claudeStatusFilePath))
        let bookmarkData = overrideFileURL == nil ? settings.claudeStatusFileBookmarkData : nil
        // The configured source can be the projects folder ("Check all" settles on it), which has activity but
        // no limits. A connected status line is still read then, and the folder supplies the activity.
        if overrideFileURL == nil, FileManager.default.fileExists(atPath: connectedFileURL.path) {
            let source = TokenPilotSecurityScopedBookmarks.resolveIfAvailable(bookmarkData: bookmarkData, fallbackURL: fileURL)
            defer { source.stop() }
            if isDirectory(source.url) {
                return SnapshotFusionService.fuseClaude(
                    statusline: parseStatuslineFile(connectedFileURL, bookmarkData: nil),
                    localJSONL: parseLocalJSONLFallback(roots: [source.url])
                )
            }
        }
        if FileManager.default.fileExists(atPath: fileURL.path) || bookmarkData != nil {
            if isDirectory(fileURL) {
                if let fallback = parseLocalJSONLFallback(roots: [fileURL]) {
                    return fallback
                }
                return ProviderSnapshot(
                    provider: .claude,
                    confidence: .low,
                    dataSource: .localLog,
                    statusMessage: "No Claude JSONL usage rows yet"
                )
            }
            let statuslineSnapshot = parseStatuslineFile(fileURL, bookmarkData: bookmarkData)
            if shouldUseLocalJSONLFallback(fileURL: fileURL, settings: settings) {
                let resolution = ProviderSourceAccess.resolve(
                    provider: .claude,
                    settings: settings,
                    defaults: fallbackProjectRoots ?? defaultClaudeProjectRoots()
                )
                defer { resolution.release() }
                if !resolution.needsUserGrant, let localSnapshot = parseLocalJSONLFallback(roots: resolution.roots) {
                    return SnapshotFusionService.fuseClaude(statusline: statuslineSnapshot, localJSONL: localSnapshot)
                }
            }
            return statuslineSnapshot
        }

        if shouldUseLocalJSONLFallback(fileURL: fileURL, settings: settings) {
            // The statusline file has its own bookmark; the projects fallback needs its own grant,
            // because a sandboxed build cannot walk ~/.claude/projects without one.
            let resolution = ProviderSourceAccess.resolve(
                provider: .claude,
                settings: settings,
                defaults: fallbackProjectRoots ?? defaultClaudeProjectRoots()
            )
            defer { resolution.release() }
            if !resolution.needsUserGrant, let fallback = parseLocalJSONLFallback(roots: resolution.roots) {
                return fallback
            }
        }

        return ProviderSnapshot(
            provider: .claude,
            confidence: .low,
            dataSource: .unknown,
            isStale: false,
            statusMessage: "Connect Claude statusline"
        )
    }

    private func shouldUseLocalJSONLFallback(fileURL: URL, settings: AppSettings) -> Bool {
        // Avoid surprising tests/users by reading ~/.claude when a custom missing statusline path was selected.
        // Fallback is allowed for the default TokenPilot statusline path or when tests inject explicit roots.
        if fallbackProjectRoots != nil { return true }
        if overrideFileURL != nil { return false }
        let configured = URL(fileURLWithPath: expandTilde(settings.claudeStatusFilePath)).standardizedFileURL.path
        let defaultPath = URL(fileURLWithPath: expandTilde(AppSettings().claudeStatusFilePath)).standardizedFileURL.path
        return configured == defaultPath && fileURL.standardizedFileURL.path == defaultPath
    }

    private func parseStatuslineFile(_ fileURL: URL, bookmarkData: Data?) -> ProviderSnapshot {
        let scopedAccess = TokenPilotSecurityScopedBookmarks.resolveIfAvailable(bookmarkData: bookmarkData, fallbackURL: fileURL)
        defer { scopedAccess.stop() }
        let readableURL = scopedAccess.url

        do {
            let data = try Data(contentsOf: readableURL)
            let rawObject: Any
            do {
                rawObject = try JSONSerialization.jsonObject(with: data)
            } catch {
                return ProviderSnapshot(provider: .claude, confidence: .low, dataSource: .officialStatusline, isStale: true, statusMessage: "Invalid JSON")
            }
            guard let json = rawObject as? [String: Any] else {
                return ProviderSnapshot(provider: .claude, confidence: .low, dataSource: .officialStatusline, isStale: true, statusMessage: "Invalid JSON")
            }

            let modDate = fileModificationDate(readableURL) ?? Date.distantPast
            let isStale = Date().timeIntervalSince(modDate) > staleThreshold

            let rateLimits = dictionary(json["rate_limits"])
            let fiveHour = parseWindow(from: firstDictionary(in: rateLimits, keys: ["five_hour", "fiveHour", "5h", "primary"]), kind: .fiveHour, stale: isStale, observedAt: modDate)
            let weekly = parseWindow(from: firstDictionary(in: rateLimits, keys: ["seven_day", "weekly", "week", "7d", "secondary"]), kind: .weekly, stale: isStale, observedAt: modDate)

            let contextWindow = dictionary(json["context_window"])
            let contextWindowUsedPercent = intValue(contextWindow?["used_percentage"] ?? contextWindow?["used_percent"] ?? contextWindow?["usage_percent"])
            let currentUsage = dictionary(contextWindow?["current_usage"]) ?? dictionary(value(json, path: "usage"))
            let inputTokens = intValue(currentUsage?["input_tokens"] ?? currentUsage?["inputTokens"] ?? currentUsage?["base_input_tokens"]) ?? 0
            let outputTokens = intValue(currentUsage?["output_tokens"] ?? currentUsage?["outputTokens"]) ?? 0
            let cacheCreation = intValue(currentUsage?["cache_creation_input_tokens"] ?? currentUsage?["cacheWriteInputTokens"] ?? currentUsage?["cache_write_input_tokens"]) ?? 0
            let cacheRead = intValue(currentUsage?["cache_read_input_tokens"] ?? currentUsage?["cacheReadInputTokens"]) ?? 0
            let totalTokens = inputTokens + outputTokens + cacheCreation + cacheRead

            let modelName = stringValue(value(json, path: "model.display_name")) ?? stringValue(json["model"])
            let totalCost = decimalValue(value(json, path: "cost.total_cost_usd") ?? json["total_cost_usd"])
            let hasRateData = fiveHour != nil || weekly != nil
            let hasTokenData = totalTokens > 0
            let hasContextData = contextWindowUsedPercent != nil

            guard hasRateData || hasTokenData || hasContextData else {
                return ProviderSnapshot(
                    provider: .claude,
                    updatedAt: modDate,
                    confidence: .low,
                    dataSource: .officialStatusline,
                    isStale: false,
                    statusMessage: "No rate limit data yet",
                    model: modelName,
                    contextWindowUsedPercent: contextWindowUsedPercent
                )
            }

            let confidence: DataConfidence = isStale ? .medium : .high
            let event = hasTokenData ? UsageEvent(
                provider: .claude,
                model: modelName,
                timestamp: modDate,
                inputTokens: inputTokens,
                outputTokens: outputTokens,
                cacheReadTokens: cacheRead,
                cacheCreationTokens: cacheCreation,
                source: "claude-statusline",
                dataSource: .officialStatusline
            ) : nil

            return ProviderSnapshot(
                provider: .claude,
                updatedAt: modDate,
                fiveHour: fiveHour,
                weekly: weekly,
                todayTokens: totalTokens,
                todayCostUSD: totalCost,
                confidence: confidence,
                dataSource: .officialStatusline,
                isStale: isStale,
                statusMessage: isStale ? "STALE · older than 5 minutes" : "Connected",
                model: modelName,
                contextWindowUsedPercent: contextWindowUsedPercent,
                events: event.map { [$0] } ?? []
            )
        } catch {
            return ProviderSnapshot(provider: .claude, confidence: .low, dataSource: .officialStatusline, isStale: true, statusMessage: "Claude statusline could not be read")
        }
    }

    private func parseLocalJSONLFallback(roots overrideRoots: [URL]? = nil) -> ProviderSnapshot? {
        let roots = overrideRoots ?? fallbackProjectRoots ?? defaultClaudeProjectRoots()
        let files = candidateFiles(in: roots, allowedExtensions: ["jsonl"], maxFiles: 80)
        guard !files.isEmpty else { return nil }

        var events: [UsageEvent] = []
        var eventsByCanonicalKey: [String: UsageEvent] = [:]
        var canonicalKeyByAlias: [String: String] = [:]
        let retentionStart = Calendar.current.date(byAdding: .day, value: -31, to: Calendar.current.startOfDay(for: Date())) ?? Date()
        jsonlReader.retainOnly(Set(files))
        for file in files where !isForbiddenCredentialPath(file) {
            let fileDate = fileModificationDate(file) ?? Date()
            let lines = jsonlReader.parsed(file, keep: { $0.event.timestamp >= retentionStart }) { line in
                guard let json = jsonObject(fromLine: line),
                      let parsed = parseClaudeJSONLEvent(json, fallbackTimestamp: fileDate) else { return nil }
                return ClaudeJSONLLine(dedupeKeys: parsed.dedupeKeys, event: parsed.event)
            }
            for parsed in lines {
                let aliases = parsed.dedupeKeys
                if aliases.isEmpty {
                    events.append(parsed.event)
                    continue
                }

                let mappedCanonicals = aliases.compactMap { canonicalKeyByAlias[$0] }
                let canonical = mappedCanonicals.first ?? aliases[0]
                let canonicalGroup = Set(mappedCanonicals + [canonical])
                var richest = parsed.event
                for key in canonicalGroup {
                    if let existing = eventsByCanonicalKey[key], isRicherClaudeEvent(existing, than: richest) {
                        richest = existing
                    }
                }
                for key in canonicalGroup where key != canonical {
                    eventsByCanonicalKey.removeValue(forKey: key)
                }
                eventsByCanonicalKey[canonical] = richest
                for (alias, mappedCanonical) in canonicalKeyByAlias where canonicalGroup.contains(mappedCanonical) {
                    canonicalKeyByAlias[alias] = canonical
                }
                for alias in aliases {
                    canonicalKeyByAlias[alias] = canonical
                }
            }
        }
        // Each message carries its canonical key, so the history store keeps one reading per message
        // even when a later refresh sees a richer line for it.
        events.append(contentsOf: eventsByCanonicalKey.map { key, event in
            var tagged = event
            tagged.sourceEventID = key
            return tagged
        })

        guard !events.isEmpty else { return nil }
        events.sort { $0.timestamp < $1.timestamp }
        let calendar = Calendar.current
        let now = Date()
        let todayEvents = events.filter { calendar.isDate($0.timestamp, inSameDayAs: now) }
        let todayTokens = todayEvents.reduce(0) { $0 + $1.totalTokens }
        let todayCacheReadTokens = todayEvents.reduce(0) { $0 + $1.cacheReadTokens }
        let newest = events.map(\.timestamp).max() ?? Date()
        let isStale = Date().timeIntervalSince(newest) > staleThreshold
        let retainedStart = calendar.date(byAdding: .day, value: -31, to: calendar.startOfDay(for: now)) ?? now
        let retained = events.filter { $0.timestamp >= retainedStart }
        let model = retained.reversed().first { $0.model?.isEmpty == false }?.model
        let cost = todayEvents.compactMap(\.estimatedCostUSD).reduce(Decimal(0), +)

        return ProviderSnapshot(
            provider: .claude,
            updatedAt: newest,
            todayTokens: todayTokens,
            todayCacheReadTokens: todayCacheReadTokens,
            todayCostUSD: cost > 0 ? cost : nil,
            confidence: .medium,
            dataSource: .localLog,
            isStale: isStale,
            // "rate limits unavailable" was true and useless: Claude Code does not write limits
            // to its local JSONL, the statusline bridge supplies them, and nothing said so.
            statusMessage: isStale ? "STALE · local JSONL older than 5 minutes" : "Local JSONL · connect the statusline for limits",
            model: model,
            events: retained
        )
    }

    private func parseClaudeJSONLEvent(_ json: [String: Any], fallbackTimestamp: Date) -> (dedupeKeys: [String], event: UsageEvent)? {
        let message = dictionary(json["message"])
        let usage = dictionary(message?["usage"]) ?? dictionary(json["usage"])
        guard let usage else { return nil }

        let inputTokens = intValue(usage["input_tokens"] ?? usage["inputTokens"]) ?? 0
        let outputTokens = intValue(usage["output_tokens"] ?? usage["outputTokens"]) ?? 0
        let cacheCreation = intValue(usage["cache_creation_input_tokens"] ?? usage["cacheWriteInputTokens"] ?? usage["cache_write_input_tokens"]) ?? 0
        let cacheRead = intValue(usage["cache_read_input_tokens"] ?? usage["cacheReadInputTokens"]) ?? 0
        guard inputTokens + outputTokens + cacheCreation + cacheRead > 0 else { return nil }

        let event = UsageEvent(
            provider: .claude,
            model: stringValue(message?["model"] ?? json["model"]),
            timestamp: dateValue(json["timestamp"] ?? json["created_at"] ?? message?["created_at"]) ?? fallbackTimestamp,
            inputTokens: inputTokens,
            outputTokens: outputTokens,
            cacheReadTokens: cacheRead,
            cacheCreationTokens: cacheCreation,
            estimatedCostUSD: decimalValue(json["costUSD"] ?? json["cost_usd"] ?? value(json, path: "cost.total_cost_usd")),
            source: "claude-jsonl",
            dataSource: .localLog
        )
        return (claudeJSONLDedupeKeys(from: json, message: message), event)
    }

    private func isRicherClaudeEvent(_ candidate: UsageEvent, than existing: UsageEvent) -> Bool {
        candidate.totalTokens > existing.totalTokens || (candidate.totalTokens == existing.totalTokens && candidate.timestamp >= existing.timestamp)
    }

    private func claudeJSONLDedupeKeys(from json: [String: Any], message: [String: Any]?) -> [String] {
        var keys: [String] = []
        if let messageID = stringValue(message?["id"] ?? json["message_id"] ?? json["messageId"]), !messageID.isEmpty {
            keys.append("message:\(messageID)")
        }
        if let requestID = stringValue(json["requestId"] ?? json["request_id"] ?? message?["requestId"] ?? message?["request_id"]), !requestID.isEmpty {
            keys.append("request:\(requestID)")
        }
        return keys
    }

    /// `observedAt` keeps the limit's own age: Claude Code logs activity without its status line too (the IDE
    /// extension, `claude -p`), and newer activity must not make an old limit look new.
    private func parseWindow(from dict: [String: Any]?, kind: LimitWindowKind, stale: Bool, observedAt: Date, now: Date = Date()) -> LimitWindow? {
        guard let dict else { return nil }
        let used = intValue(dict["used_percentage"] ?? dict["used_percent"] ?? dict["percent"] ?? dict["usage_percent"] ?? dict["usedPercent"])
        let resetAt = dateValue(dict["resets_at"] ?? dict["reset_at"] ?? dict["resetAt"] ?? dict["resetsAt"] ?? dict["reset_at_time"] ?? dict["resetAtTime"])
        // A window whose reset has passed describes a cycle that is over. Claude Code only rewrites
        // the statusline while it runs, so after someone stops at 92% the file kept saying 92% for
        // hours past the reset — a red critical menu bar for a window that had long since refilled.
        // The Codex parsers already drop these.
        if let resetAt, resetAt <= now { return nil }
        guard used != nil || resetAt != nil else { return nil }
        return LimitWindow(kind: kind, usedPercent: used, resetAt: resetAt, confidence: stale ? .medium : .high, observedAt: observedAt)
    }

    private func defaultClaudeProjectRoots() -> [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        var roots = [
            home.appendingPathComponent(".claude/projects", isDirectory: true),
            home.appendingPathComponent(".config/claude/projects", isDirectory: true)
        ]
        if let configDir = ProcessInfo.processInfo.environment["CLAUDE_CONFIG_DIR"], !configDir.isEmpty {
            roots.append(URL(fileURLWithPath: configDir).appendingPathComponent("projects", isDirectory: true))
        }
        return roots
    }
}

// MARK: - Gemini Telemetry Adapter

public final class GeminiTelemetryAdapter: ProviderAdapter, Sendable {
    public let provider: Provider = .gemini
    private let overrideLogURL: URL?
    private let fallbackLogURLs: [URL]
    private let homeDirectory: URL?
    private let staleThreshold: TimeInterval
    private struct AntigravityCapacityPercent {
        var usedPercent: Int
        var timestamp: Date
    }


    public init(logURL: URL? = nil, logURLs: [URL] = [], homeDirectory: URL? = nil, staleThreshold: TimeInterval = 300) {
        self.overrideLogURL = logURL
        self.fallbackLogURLs = logURLs
        self.homeDirectory = homeDirectory
        self.staleThreshold = staleThreshold
    }

    public func snapshot(settings: AppSettings) async -> ProviderSnapshot {
        guard settings.geminiEnabled else {
            return ProviderSnapshot(provider: .gemini, confidence: .low, statusMessage: "Disabled")
        }

        let path = settings.geminiTelemetryLogPath.trimmingCharacters(in: .whitespacesAndNewlines)
        let configuredURL = overrideLogURL ?? (path.isEmpty ? nil : URL(fileURLWithPath: resolvePath(path)))
        let bookmarkData = overrideLogURL == nil ? settings.geminiTelemetrySourceBookmarkData : nil
        // The folder picked in the Inspector adds a location. A file chosen in the advanced window has
        // its own bookmark and keeps working beside it.
        let grant = overrideLogURL == nil
            ? ProviderSourceAccess.resolve(provider: .gemini, settings: settings, defaults: [])
            : nil
        defer { grant?.release() }
        let grantedURLs = grant?.roots ?? []
        // Beside a granted folder, a default file that cannot be opened is the sandbox at work. Trying it
        // anyway reported "could not be read" about a folder that had opened.
        func isWorthOpening(_ url: URL) -> Bool {
            grantedURLs.isEmpty || FileManager.default.isReadableFile(atPath: url.path)
        }
        let configuredExists = configuredURL.map { FileManager.default.fileExists(atPath: $0.path) } ?? false
        let scopedAccess: TokenPilotSecurityScopedResourceAccess?
        var inputURLs: [URL] = []

        if let configuredURL, bookmarkData != nil || (configuredExists && isWorthOpening(configuredURL)) {
            let access = TokenPilotSecurityScopedBookmarks.resolveIfAvailable(
                bookmarkData: bookmarkData,
                fallbackURL: configuredURL
            )
            scopedAccess = access
            inputURLs.append(access.url)
        } else {
            scopedAccess = nil
        }

        let fallbackInputURLs = overrideLogURL == nil && bookmarkData == nil
            ? fallbackLogURLsExcludingConfigured(configuredURL).filter(isWorthOpening)
            : []
        let usesFallbackImmediately = shouldUseFallbackLogURLs(configuredPath: path, configuredExists: configuredExists)
        if overrideLogURL == nil,
           bookmarkData == nil,
           configuredPathAllowsFallback(path),
           let antigravityStatuslineURL = fallbackInputURLs.first(where: isAntigravityStatuslineURL) {
            inputURLs.append(antigravityStatuslineURL)
        }
        if overrideLogURL == nil, bookmarkData == nil, usesFallbackImmediately {
            inputURLs.append(contentsOf: fallbackInputURLs)
        }
        inputURLs.append(contentsOf: grantedURLs)
        inputURLs = deduplicateURLs(inputURLs)

        guard !inputURLs.isEmpty else {
            return ProviderSnapshot(provider: .gemini, confidence: .low, statusMessage: "Select Antigravity statusline JSON or legacy Gemini source")
        }
        defer { scopedAccess?.stop() }
        // The folder can be the wrong one, and "waiting for the first session" would never come true.
        if !grantedURLs.isEmpty, (inputURLs + fallbackInputURLs).allSatisfy({ geminiInputFiles(from: $0).isEmpty }) {
            return ProviderSnapshot(provider: .gemini, confidence: .low, statusMessage: "Antigravity statusline or Gemini telemetry not found")
        }

        func readEvents(from urls: [URL]) -> ([UsageEvent], Error?, AntigravityCapacityPercent?) {
            let files = urls.flatMap { geminiInputFiles(from: $0) }
            var collectedEvents: [UsageEvent] = []
            var collectedReadError: Error?
            var latestCapacity: AntigravityCapacityPercent?
            for file in files {
                do {
                    let content = try tokenPilotBoundedTextContents(of: file)
                    collectedEvents.append(contentsOf: parseEvents(from: content, fileURL: file))
                    if let capacity = parseAntigravityCapacityPercent(from: content, fileURL: file),
                       latestCapacity == nil || capacity.timestamp > latestCapacity!.timestamp {
                        latestCapacity = capacity
                    }
                } catch {
                    collectedReadError = error
                }
            }
            return (deduplicatedGeminiEvents(collectedEvents), collectedReadError, latestCapacity)
        }

        var (events, readError, bridgeCapacity) = readEvents(from: inputURLs)
        events = preferAntigravityStatuslineEvents(events)
        if events.isEmpty, readError == nil, !usesFallbackImmediately, !fallbackInputURLs.isEmpty {
            let fallbackResult = readEvents(from: fallbackInputURLs)
            events = preferAntigravityStatuslineEvents(fallbackResult.0)
            readError = fallbackResult.1
            bridgeCapacity = fallbackResult.2 ?? bridgeCapacity
        }

        if events.isEmpty, let bridgeCapacity {
            let isStale = Date().timeIntervalSince(bridgeCapacity.timestamp) > staleThreshold
            return ProviderSnapshot(
                provider: .gemini,
                updatedAt: bridgeCapacity.timestamp,
                confidence: isStale ? .medium : .high,
                dataSource: .officialStatusline,
                isStale: isStale,
                statusMessage: isStale ? "STALE · older than 5 minutes" : "Connected",
                contextWindowUsedPercent: bridgeCapacity.usedPercent,
                events: []
            )
        }
        guard !events.isEmpty else {
            // A resolved, readable, empty source is the bridge sitting installed and never written
            // — worth saying, because "no events yet" reads as a fault the user should chase.
            let message = readError == nil ? "Statusline connected · waiting for the first session" : "Antigravity/Gemini data could not be read"
            return ProviderSnapshot(provider: .gemini, confidence: .low, dataSource: .unknown, isStale: readError != nil, statusMessage: message)
        }

        let calendar = Calendar.current
        let now = Date()
        let todayEvents = events.filter { calendar.isDate($0.timestamp, inSameDayAs: now) }
        let startOfToday = calendar.startOfDay(for: now)
        let startOfLast7Days = calendar.date(byAdding: .day, value: -6, to: startOfToday) ?? startOfToday
        let startOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) ?? startOfToday
        let retainedStart = min(startOfLast7Days, startOfMonth)
        let retainedEvents = events.filter { $0.timestamp >= retainedStart }
        let todayTokens = todayEvents.reduce(0) { $0 + $1.totalTokens }
        let todayCacheReadTokens = todayEvents.reduce(0) { $0 + $1.cacheReadTokens }
        let todayRequests = todayEvents.reduce(0) { $0 + $1.requestCount }
        let shouldShowDailyRequests = todayRequests > 0
        let newestTimestamp = events.map(\.timestamp).max() ?? Date.distantPast
        let isStale = Date().timeIntervalSince(newestTimestamp) > staleThreshold
        let confidence: DataConfidence = isStale ? .medium : .high
        let model = events.reversed().first { $0.model?.isEmpty == false }?.model
        let dataSource = dominantGeminiDataSource(in: retainedEvents)

        return ProviderSnapshot(
            provider: .gemini,
            updatedAt: newestTimestamp,
            dailyRequestsUsed: shouldShowDailyRequests ? todayRequests : nil,
            dailyRequestsLimit: shouldShowDailyRequests ? settings.geminiDailyRequestCap : nil,
            todayTokens: todayTokens,
            todayCacheReadTokens: todayCacheReadTokens,
            confidence: confidence,
            dataSource: dataSource,
            isStale: isStale,
            statusMessage: isStale ? "STALE · older than 5 minutes" : "Connected",
            model: model,
            contextWindowUsedPercent: dataSource == .officialStatusline ? bridgeCapacity?.usedPercent : nil,
            events: retainedEvents
        )
    }

    private func shouldUseFallbackLogURLs(configuredPath: String, configuredExists: Bool) -> Bool {
        configuredPathAllowsFallback(configuredPath) && !configuredExists
    }

    private func resolvePath(_ path: String) -> String {
        guard let homeDirectory else { return expandTilde(path) }
        if path == "~" { return homeDirectory.path }
        if path.hasPrefix("~/") {
            return homeDirectory.appendingPathComponent(String(path.dropFirst(2))).path
        }
        return expandTilde(path)
    }

    private func configuredPathAllowsFallback(_ configuredPath: String) -> Bool {
        let trimmed = configuredPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        let configured = URL(fileURLWithPath: resolvePath(trimmed)).standardizedFileURL.path
        let configuredName = URL(fileURLWithPath: resolvePath(trimmed)).lastPathComponent.lowercased()
        let defaultPath = URL(fileURLWithPath: resolvePath(AppSettings.defaultAntigravityStatuslinePath)).standardizedFileURL.path
        let legacyPath = URL(fileURLWithPath: resolvePath(AppSettings.legacyGeminiTelemetryPath)).standardizedFileURL.path
        let legacySuffix = "/.gemini/telemetry.log"
        if configuredName == "antigravity-statusline.json" { return true }
        if configured.hasSuffix(legacySuffix) { return true }
        return configured == defaultPath || configured == legacyPath
    }

    private func fallbackLogURLsExcludingConfigured(_ configuredURL: URL?) -> [URL] {
        let configuredPath = configuredURL?.standardizedFileURL.path
        return fallbackLogURLs.filter { url in
            FileManager.default.fileExists(atPath: url.path)
                && url.standardizedFileURL.path != configuredPath
        }
    }

    private func isAntigravityStatuslineURL(_ url: URL) -> Bool {
        url.lastPathComponent.lowercased() == "antigravity-statusline.json"
    }

    private func preferAntigravityStatuslineEvents(_ events: [UsageEvent]) -> [UsageEvent] {
        let statuslineEvents = events.filter { $0.source == "antigravity-statusline" }
        guard !statuslineEvents.isEmpty else { return events }
        let calendar = Calendar.current
        let statuslineDays = Set(statuslineEvents.map { calendar.startOfDay(for: $0.timestamp) })
        return events.filter { event in
            if event.source == "antigravity-statusline" { return true }
            return !statuslineDays.contains(calendar.startOfDay(for: event.timestamp))
        }
    }

    private func deduplicateURLs(_ urls: [URL]) -> [URL] {
        var seen = Set<String>()
        return urls.filter { url in
            seen.insert(url.standardizedFileURL.path).inserted
        }
    }

    private func dominantGeminiDataSource(in events: [UsageEvent]) -> UsageDataSource {
        guard let first = events.first?.dataSource else { return .unknown }
        return events.allSatisfy { $0.dataSource == first } ? first : .localLog
    }

    private func deduplicatedGeminiEvents(_ events: [UsageEvent]) -> [UsageEvent] {
        var seen = Set<String>()
        return events.filter { event in
            let key = [
                "\(Int(event.timestamp.timeIntervalSince1970 * 1_000))",
                event.model ?? "",
                "\(event.inputTokens)",
                "\(event.outputTokens)",
                "\(event.cacheReadTokens)",
                "\(event.cacheCreationTokens)",
                "\(event.reasoningTokens)",
                "\(event.toolTokens)",
                "\(event.totalTokens)",
                event.authType ?? "",
                event.durationMS.map(String.init) ?? ""
            ].joined(separator: "|")
            return seen.insert(key).inserted
        }
    }

    private func geminiInputFiles(from url: URL) -> [URL] {
        guard !isForbiddenCredentialPath(url) else { return [] }
        if isDirectory(url) {
            return candidateFiles(in: [url], allowedExtensions: ["json", "log"], maxFiles: 120)
                .filter(isApprovedGeminiInputFile)
        }
        return isApprovedGeminiInputFile(url) ? [url] : []
    }

    private func isApprovedGeminiInputFile(_ url: URL) -> Bool {
        switch url.lastPathComponent.lowercased() {
        case "antigravity-statusline.json", "telemetry.log":
            return true
        default:
            return false
        }
    }

    private func parseEvents(from content: String, fileURL: URL) -> [UsageEvent] {
        let fallbackTimestamp = fileModificationDate(fileURL) ?? Date()
        let jsonDocuments = parseJSONDocuments(from: content)
        let documentEvents = jsonDocuments.flatMap { parseGeminiJSONValue($0, fallbackTimestamp: fallbackTimestamp) }
        let lineEvents = content.components(separatedBy: .newlines).flatMap { line -> [UsageEvent] in
            guard let json = jsonObject(fromLine: line) else { return [] }
            return parseGeminiJSONDictionary(json, fallbackTimestamp: fallbackTimestamp)
        }
        if !documentEvents.isEmpty {
            return lineEvents.count > documentEvents.count ? lineEvents : documentEvents
        }
        return lineEvents
    }

    private func parseAntigravityCapacityPercent(from content: String, fileURL: URL) -> AntigravityCapacityPercent? {
        let fallbackTimestamp = fileModificationDate(fileURL) ?? Date()
        let documentSamples = parseJSONDocuments(from: content)
            .flatMap { parseAntigravityCapacityPercentValue($0, fallbackTimestamp: fallbackTimestamp) }
        let lineSamples = content.components(separatedBy: .newlines).flatMap { line -> [AntigravityCapacityPercent] in
            guard let json = jsonObject(fromLine: line) else { return [] }
            return parseAntigravityCapacityPercentDictionary(json, fallbackTimestamp: fallbackTimestamp)
        }
        return (documentSamples + lineSamples).max { $0.timestamp < $1.timestamp }
    }

    private func parseAntigravityCapacityPercentValue(_ value: Any, fallbackTimestamp: Date) -> [AntigravityCapacityPercent] {
        if let dictionary = value as? [String: Any] {
            return parseAntigravityCapacityPercentDictionary(dictionary, fallbackTimestamp: fallbackTimestamp)
        }
        if let array = value as? [Any] {
            return array.flatMap { parseAntigravityCapacityPercentValue($0, fallbackTimestamp: fallbackTimestamp) }
        }
        return []
    }

    private func parseAntigravityCapacityPercentDictionary(_ json: [String: Any], fallbackTimestamp: Date) -> [AntigravityCapacityPercent] {
        let effectiveFallback = timestampValue(from: json, candidates: [json]) ?? fallbackTimestamp
        var samples: [AntigravityCapacityPercent] = []
        if let sample = makeAntigravityCapacityPercent(from: json, fallbackTimestamp: effectiveFallback) {
            samples.append(sample)
        }
        if let messages = json["messages"] as? [Any] {
            samples.append(contentsOf: messages.flatMap { parseAntigravityCapacityPercentValue($0, fallbackTimestamp: effectiveFallback) })
        }
        return samples
    }

    private func makeAntigravityCapacityPercent(from json: [String: Any], fallbackTimestamp: Date) -> AntigravityCapacityPercent? {
        let product = stringValue(json["product"])?.lowercased()
        guard product == "antigravity-cli" || product == "antigravity",
              let contextWindow = dictionary(json["context_window"]) else {
            return nil
        }

        let usedPercent = geminiPercentValue(contextWindow["used_percentage"] ?? contextWindow["used_percent"] ?? contextWindow["usage_percent"])
        let remainingPercent = geminiPercentValue(contextWindow["remaining_percentage"] ?? contextWindow["remaining_percent"])
        var used = usedPercent ?? remainingPercent.map { min(max(100 - $0, 0), 100) }
        if used == nil,
           let size = intValue(contextWindow["context_window_size"] ?? contextWindow["contextWindowSize"]),
           size > 0 {
            let input = intValue(contextWindow["total_input_tokens"] ?? contextWindow["totalInputTokens"]) ?? 0
            let output = intValue(contextWindow["total_output_tokens"] ?? contextWindow["totalOutputTokens"]) ?? 0
            used = min(max(Int((Double(input + output) / Double(size) * 100).rounded()), 0), 100)
        }
        guard let used else { return nil }
        let timestamp = timestampValue(from: json, candidates: [contextWindow, json]) ?? fallbackTimestamp
        return AntigravityCapacityPercent(usedPercent: used, timestamp: timestamp)
    }

    private func geminiPercentValue(_ value: Any?) -> Int? {
        let raw: Double?
        if let number = value as? NSNumber {
            raw = number.doubleValue
        } else if let double = value as? Double {
            raw = double
        } else if let int = value as? Int {
            raw = Double(int)
        } else if let string = value as? String {
            raw = Double(string.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "%", with: ""))
        } else {
            raw = nil
        }
        guard let raw else { return nil }
        // `< 1`, not `<= 1`: an integer 1 means one percent used. Read as the fraction 1.0 it
        // rescaled a window that had just reset to 100% — a critical menu bar reading and a
        // "limit reached" alert for a window that was 99% free. `KiroUsageLimitsAdapter` is right.
        let percent = raw > 0 && raw < 1 ? raw * 100 : raw
        return min(max(Int(bounded: percent.rounded()), 0), 100)
    }

    private func parseJSONDocuments(from content: String) -> [Any] {
        guard let data = content.data(using: .utf8) else { return [] }
        if let root = try? JSONSerialization.jsonObject(with: data) {
            return [root]
        }

        var documents: [Any] = []
        var startIndex: String.Index?
        var depth = 0
        var inString = false
        var escaping = false
        var index = content.startIndex

        while index < content.endIndex {
            let character = content[index]

            if inString {
                if escaping {
                    escaping = false
                } else if character == "\\" {
                    escaping = true
                } else if character == "\"" {
                    inString = false
                }
            } else if character == "\"" {
                inString = true
            } else if character == "{" || character == "[" {
                if depth == 0 {
                    startIndex = index
                }
                depth += 1
            } else if character == "}" || character == "]", depth > 0 {
                depth -= 1
                if depth == 0, let documentStart = startIndex {
                    let endIndex = content.index(after: index)
                    let fragment = String(content[documentStart..<endIndex])
                    if let fragmentData = fragment.data(using: .utf8),
                       let root = try? JSONSerialization.jsonObject(with: fragmentData) {
                        documents.append(root)
                    }
                    startIndex = nil
                }
            }

            index = content.index(after: index)
        }

        return documents
    }

    private func parseGeminiJSONValue(_ value: Any, fallbackTimestamp: Date) -> [UsageEvent] {
        if let dictionary = value as? [String: Any] {
            return parseGeminiJSONDictionary(dictionary, fallbackTimestamp: fallbackTimestamp)
        }
        if let array = value as? [Any] {
            return array.flatMap { parseGeminiJSONValue($0, fallbackTimestamp: fallbackTimestamp) }
        }
        return []
    }

    private func parseGeminiJSONDictionary(_ json: [String: Any], fallbackTimestamp: Date) -> [UsageEvent] {
        let effectiveFallback = timestampValue(from: json, candidates: [json]) ?? fallbackTimestamp
        var events: [UsageEvent] = []
        let messageEvents = (json["messages"] as? [Any])?.flatMap { parseGeminiJSONValue($0, fallbackTimestamp: effectiveFallback) } ?? []
        if let antigravity = parseAntigravityStatuslineEvent(from: json, fallbackTimestamp: effectiveFallback) {
            events.append(antigravity)
        } else if let telemetry = parseTelemetryEvent(from: json) {
            events.append(telemetry)
        } else if messageEvents.isEmpty, let session = parseSessionTokenEvent(from: json, fallbackTimestamp: effectiveFallback) {
            events.append(session)
        }
        events.append(contentsOf: messageEvents)
        if messageEvents.isEmpty, let stats = dictionary(json["stats"]) {
            events.append(contentsOf: parseGeminiStatsEvents(from: stats, rootJSON: json, fallbackTimestamp: effectiveFallback))
        }
        return events
    }

    private func parseGeminiStatsEvents(from stats: [String: Any], rootJSON: [String: Any], fallbackTimestamp: Date) -> [UsageEvent] {
        var events: [UsageEvent] = []
        if let models = dictionary(stats["models"]), !models.isEmpty {
            for (modelName, rawModelValue) in models {
                let modelDictionary = dictionary(rawModelValue) ?? [:]
                let tokens = dictionary(modelDictionary["tokens"]) ?? modelDictionary
                var modelCandidate = modelDictionary
                modelCandidate["model"] = modelName
                if let event = makeGeminiEvent(
                    from: [tokens, modelCandidate, stats, rootJSON],
                    rootJSON: rootJSON,
                    fallbackTimestamp: fallbackTimestamp,
                    source: "gemini-session-log",
                    dataSource: .localLog
                ) {
                    events.append(event)
                }
            }
            return events
        }
        if let tokens = dictionary(stats["tokens"]),
           let event = makeGeminiEvent(
                from: [tokens, stats, rootJSON],
                rootJSON: rootJSON,
                fallbackTimestamp: fallbackTimestamp,
                source: "gemini-session-log",
                dataSource: .localLog
           ) {
            events.append(event)
        }
        return events
    }

    private func parseAntigravityStatuslineEvent(from json: [String: Any], fallbackTimestamp: Date) -> UsageEvent? {
        let product = stringValue(json["product"])?.lowercased()
        guard product == "antigravity-cli" || product == "antigravity" else { return nil }

        guard let contextWindow = dictionary(json["context_window"]) else { return nil }
        let currentUsage = dictionary(contextWindow["current_usage"]) ?? [:]

        let contextInputTokens = intValue(contextWindow["total_input_tokens"] ?? contextWindow["totalInputTokens"]) ?? 0
        let contextOutputTokens = intValue(contextWindow["total_output_tokens"] ?? contextWindow["totalOutputTokens"]) ?? 0
        let contextTotalTokens = contextInputTokens + contextOutputTokens

        let currentInputTokens = intValue(currentUsage["input_tokens"] ?? currentUsage["inputTokens"]) ?? 0
        let currentOutputTokens = intValue(currentUsage["output_tokens"] ?? currentUsage["outputTokens"]) ?? 0
        let currentCacheCreation = intValue(currentUsage["cache_creation_input_tokens"] ?? currentUsage["cacheCreationInputTokens"] ?? currentUsage["cache_creation_tokens"]) ?? 0
        let currentCacheRead = intValue(currentUsage["cache_read_input_tokens"] ?? currentUsage["cacheReadInputTokens"] ?? currentUsage["cache_read_tokens"]) ?? 0
        let currentTotalTokens = currentInputTokens + currentOutputTokens + currentCacheCreation + currentCacheRead
        guard contextTotalTokens > 0 || currentTotalTokens > 0 else { return nil }

        let usesContextTotals = contextTotalTokens > 0
        let modelName = stringValue(value(json, path: "model.display_name"))
            ?? stringValue(value(json, path: "model.id"))
            ?? stringValue(json["model"])
        let timestamp = timestampValue(from: json, candidates: [contextWindow, currentUsage, json]) ?? fallbackTimestamp
        return UsageEvent(
            provider: .gemini,
            model: modelName,
            timestamp: timestamp,
            inputTokens: usesContextTotals ? contextInputTokens : currentInputTokens,
            outputTokens: usesContextTotals ? contextOutputTokens : currentOutputTokens,
            cacheReadTokens: usesContextTotals ? 0 : currentCacheRead,
            cacheCreationTokens: usesContextTotals ? 0 : currentCacheCreation,
            requestCount: 0,
            source: "antigravity-statusline",
            dataSource: .officialStatusline,
            totalTokensOverride: usesContextTotals ? contextTotalTokens : nil
        )
    }

    private func parseTelemetryEvent(from json: [String: Any]) -> UsageEvent? {
        let attributes = dictionary(json["attributes"])
        let metadata = dictionary(json["metadata"])
        let eventNameCandidates: [Any?] = [
            json["name"],
            json["event"],
            json["event.name"],
            attributes?["event.name"],
            attributes?["name"],
            attributes?["event"],
            metadata?["event.name"],
            value(json, path: "attributes.event.name"),
            value(json, path: "metadata.event.name")
        ]
        var eventName: String?
        for candidate in eventNameCandidates {
            if let candidateName = stringValue(candidate), !candidateName.isEmpty {
                eventName = candidateName
                break
            }
        }
        let isAPIResponseEvent = eventName == "gemini_cli.api_response" || containsString("gemini_cli.api_response", in: json)
        guard isAPIResponseEvent else { return nil }

        let candidates = [
            dictionary(json["payload"]),
            attributes,
            metadata,
            dictionary(value(json, path: "resource.attributes")),
            dictionary(json["body"]),
            dictionary(value(json, path: "body")),
            json
        ].compactMap { $0 }

        return makeGeminiEvent(from: candidates, rootJSON: json, source: "gemini-telemetry", dataSource: .officialTelemetry)
    }

    private func parseSessionTokenEvent(from json: [String: Any], fallbackTimestamp: Date) -> UsageEvent? {
        let tokenCandidate = dictionary(json["tokens"])
            ?? dictionary(json["token_usage"])
            ?? dictionary(json["usage"])
            ?? dictionary(value(json, path: "metadata.tokens"))
            ?? dictionary(value(json, path: "payload.tokens"))
        guard let tokenCandidate else { return nil }
        let candidates = [tokenCandidate, dictionary(json["metadata"]), dictionary(json["payload"]), json].compactMap { $0 }
        return makeGeminiEvent(from: candidates, rootJSON: json, fallbackTimestamp: fallbackTimestamp, source: "gemini-session-log", dataSource: .localLog)
    }

    private func makeGeminiEvent(
        from candidates: [[String: Any]],
        rootJSON: [String: Any],
        fallbackTimestamp: Date? = nil,
        source: String,
        dataSource: UsageDataSource
    ) -> UsageEvent? {
        func firstInt(_ keys: [String]) -> Int? {
            for candidate in candidates {
                for key in keys {
                    if let value = intValue(candidate[key]) { return value }
                }
            }
            return nil
        }

        func firstString(_ keys: [String]) -> String? {
            for candidate in candidates {
                for key in keys {
                    if let value = stringValue(candidate[key]), !value.isEmpty { return value }
                }
            }
            return nil
        }

        let total = firstInt(["total_token_count", "totalTokens", "total_tokens", "total"])
        var inputTokens = firstInt(["input_token_count", "input_tokens", "prompt_tokens", "prompt", "input"] ) ?? 0
        let outputTokens = firstInt(["output_token_count", "output_tokens", "completion_tokens", "candidate_tokens", "candidates_token_count", "candidates", "output"] ) ?? 0
        let cacheRead = firstInt(["cached_content_token_count", "cache_read_tokens", "cached_tokens", "cached", "cache"] ) ?? 0
        let reasoning = firstInt(["thoughts_token_count", "reasoning_tokens", "thought_tokens", "thoughts"] ) ?? 0
        let tool = firstInt(["tool_token_count", "tool_tokens", "tool"] ) ?? 0
        let componentTotal = inputTokens + outputTokens + cacheRead + reasoning + tool
        if componentTotal == 0, let total, total > 0 {
            inputTokens = total
        }

        guard inputTokens + outputTokens + cacheRead + reasoning + tool > 0 || (total ?? 0) > 0 else { return nil }

        let timestamp = timestampValue(from: rootJSON, candidates: candidates) ?? fallbackTimestamp ?? Date()
        let totalOverride: Int?
        if let total, total > 0, dataSource == .officialTelemetry || total >= componentTotal || componentTotal == 0 {
            totalOverride = total
        } else {
            totalOverride = nil
        }
        return UsageEvent(
            provider: .gemini,
            model: firstString(["model", "model_name"]),
            timestamp: timestamp,
            inputTokens: inputTokens,
            outputTokens: outputTokens,
            cacheReadTokens: cacheRead,
            reasoningTokens: reasoning,
            toolTokens: tool,
            requestCount: 1,
            source: source,
            dataSource: dataSource,
            authType: firstString(["auth_type", "authType"]),
            durationMS: firstInt(["duration_ms", "durationMS"]),
            totalTokensOverride: totalOverride
        )
    }

    private func timestampValue(from json: [String: Any], candidates: [[String: Any]]) -> Date? {
        if let direct = dateFromTimestampFields(in: json) { return direct }
        for candidate in candidates {
            if let date = dateFromTimestampFields(in: candidate) { return date }
        }
        return nil
    }

    private func dateFromTimestampFields(in dictionary: [String: Any]) -> Date? {
        let dateCandidates: [Any?] = [
            dictionary["timestamp"],
            dictionary["event.timestamp"],
            dictionary["time"],
            dictionary["observedTimestamp"],
            dictionary["startTime"],
            dictionary["start_time"],
            dictionary["createdAt"],
            dictionary["created_at"]
        ]
        for candidate in dateCandidates {
            if let date = dateValue(candidate) { return date }
        }
        if let nanos = int64Value(dictionary["time_unix_nano"] ?? dictionary["timeUnixNano"] ?? dictionary["observed_time_unix_nano"]), nanos > 0 {
            return Date(timeIntervalSince1970: TimeInterval(nanos) / 1_000_000_000)
        }
        if let hrTime = dictionary["hrTime"] as? [Any], hrTime.count >= 2,
           let seconds = int64Value(hrTime[0]),
           let nanos = int64Value(hrTime[1]) {
            return Date(epoch: TimeInterval(seconds) + TimeInterval(nanos) / 1_000_000_000)
        }
        return nil
    }
}

// MARK: - Codex Limit Hints Adapter

public final class CodexWebUsageAdapter: ProviderAdapter, @unchecked Sendable {
    public let provider: Provider = .codex
    private let authFileURL: URL?
    private let httpClient: any CodexWebUsageHTTPClient
    private let appServerClient: (any CodexAppServerRateLimitClient)?
    private let endpointURL: URL
    private let allowLegacyDirectHTTP: Bool
    private let environment: [String: String]
    private let currentHomeDirectory: URL
    private let now: @Sendable () -> Date

    public init(
        authFileURL: URL? = nil,
        httpClient: any CodexWebUsageHTTPClient = URLSessionCodexWebUsageHTTPClient(),
        appServerClient: (any CodexAppServerRateLimitClient)? = CodexAppServerRateLimitProcessClient(),
        endpointURL: URL = URL(string: "https://chatgpt.com/backend-api/wham/usage") ?? URL(fileURLWithPath: "/dev/null"),
        // Legacy compatibility/test-only path. Keep false for production so TokenPilot never
        // reads Codex auth files or calls credentialed web endpoints by default.
        allowLegacyDirectHTTP: Bool = false,
        environment: [String: String] = ProcessInfo.processInfo.environment,
        currentHomeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.authFileURL = authFileURL
        self.httpClient = httpClient
        self.appServerClient = appServerClient
        self.endpointURL = endpointURL
        self.allowLegacyDirectHTTP = allowLegacyDirectHTTP
        self.environment = environment
        self.currentHomeDirectory = currentHomeDirectory.standardizedFileURL
        self.now = now
    }

    public func snapshot(settings: AppSettings) async -> ProviderSnapshot {
        guard settings.codexEnabled else {
            return ProviderSnapshot(provider: .codex, confidence: .low, statusMessage: "Disabled")
        }
        guard settings.codexManual.webConnectorEnabled else {
            return ProviderSnapshot(
                provider: .codex,
                confidence: .low,
                dataSource: .unknown,
                statusMessage: "Codex limit hints connector off"
            )
        }

        if let appServerClient {
            do {
                let data = try await appServerClient.readRateLimits()
                return codexAppServerSnapshot(from: data)
            } catch {
                return codexWebErrorSnapshot("Codex app-server limit hints unavailable")
            }
        }

        guard allowLegacyDirectHTTP else {
            return codexWebErrorSnapshot("Codex app-server limit hints unavailable · direct HTTP disabled")
        }

        return await directHTTPSnapshot()
    }
    public func refresh(settings: AppSettings, now: Date) async -> ProviderRefreshResult {
        guard settings.codexEnabled else {
            let snapshot = ProviderSnapshot(provider: .codex, updatedAt: now, confidence: .low, statusMessage: "Disabled")
            return ProviderRefreshResult(
                snapshot: snapshot,
                typedErrors: [CapacityRefreshError(provider: .codex, category: .disabled, code: "providerDisabled", redactedMessage: "Codex is disabled.")],
                observedAt: now
            )
        }
        guard settings.codexManual.webConnectorEnabled else {
            let snapshot = ProviderSnapshot(provider: .codex, updatedAt: now, confidence: .low, dataSource: .unknown, statusMessage: "Codex limit hints connector off")
            return ProviderRefreshResult(
                snapshot: snapshot,
                typedErrors: [],
                observedAt: now
            )
        }

        if let appServerClient {
            do {
                let data = try await appServerClient.readRateLimits()
                var snapshot = codexAppServerSnapshot(from: data)
                snapshot.updatedAt = now
                let observations = CapacityObservationFactory.observations(from: snapshot, settings: settings, observedAt: now)
                return ProviderRefreshResult(
                    snapshot: snapshot,
                    capacityObservations: observations,
                    typedErrors: CapacityObservationFactory.errors(from: snapshot, provider: .codex),
                    observedAt: now
                )
            } catch {
                let snapshot = ProviderSnapshot(provider: .codex, updatedAt: now, confidence: .low, dataSource: .webUsage, isExperimental: true, statusMessage: "Codex app-server limit hints unavailable")
                return ProviderRefreshResult(
                    snapshot: snapshot,
                    typedErrors: [codexRefreshError(from: error)],
                    observedAt: now
                )
            }
        }

        var snapshot = await snapshot(settings: settings)
        snapshot.updatedAt = now
        return ProviderRefreshResult(
            snapshot: snapshot,
            capacityObservations: CapacityObservationFactory.observations(from: snapshot, settings: settings, observedAt: now),
            typedErrors: CapacityObservationFactory.errors(from: snapshot, provider: .codex),
            observedAt: now
        )
    }

    private func codexRefreshError(from error: Error) -> CapacityRefreshError {
        let category: CapacityRefreshErrorCategory
        let code: String
        if let codexError = error as? CodexAppServerRateLimitError {
            switch codexError {
            case .executableNotTrusted:
                category = .processFailure
                code = "codexExecutableUnavailable"
            case .timeout:
                category = .timeout
                code = "codexAppServerTimeout"
            case .malformedResponse:
                category = .malformedResponse
                code = "codexAppServerMalformed"
            case .outputLimitExceeded:
                category = .outputLimitExceeded
                code = "codexAppServerOutputLimit"
            case .cancelled:
                category = .cancelled
                code = "codexAppServerCancelled"
            case .launchFailed:
                category = .processFailure
                code = "codexAppServerLaunchFailed"
            case .noResponse:
                category = .malformedResponse
                code = "codexAppServerNoResponse"
            }
        } else {
            category = .processFailure
            code = "codexAppServerUnavailable"
        }
        return CapacityRefreshError(provider: .codex, category: category, code: code, redactedMessage: "Codex app-server limit hints unavailable.")
    }

    private func directHTTPSnapshot() async -> ProviderSnapshot {
        codexWebErrorSnapshot("Codex app-server limit hints unavailable · direct HTTP disabled")
    }

    private func codexAppServerSnapshot(from data: Data) -> ProviderSnapshot {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return codexWebErrorSnapshot("Codex app-server limit hints parse error")
        }

        if let error = dictionary(object["error"]) {
            let rawMessage = stringValue(error["message"]) ?? "request failed"
            let lowerMessage = rawMessage.lowercased()
            if lowerMessage.contains("authentication required") || lowerMessage.contains("not_logged_in") || lowerMessage.contains("not logged in") {
                return codexWebErrorSnapshot("Codex app-server auth required · run codex login")
            }
            return codexWebErrorSnapshot("Codex app-server limit hints error · \(redactedCodexStatusDetail(rawMessage))")
        }

        let payload = dictionary(object["result"]) ?? dictionary(object["params"]) ?? object
        let windows = codexAppServerRateLimitWindows(from: payload)
        guard windows.fiveHour != nil || windows.weekly != nil else {
            return codexWebErrorSnapshot("Codex app-server limit hints rate limits unavailable")
        }

        let planKeys = ["planType", "plan_type", "plan", "chatgptPlanType", "account_plan"]
        let plan = firstString(in: payload, keys: planKeys)
            ?? firstString(in: dictionary(payload["rateLimits"]) ?? [:], keys: planKeys)
            ?? firstStringRecursively(in: payload, keys: planKeys)
        return ProviderSnapshot(
            provider: .codex,
            updatedAt: now(),
            fiveHour: windows.fiveHour,
            weekly: windows.weekly,
            confidence: .high,
            dataSource: .webUsage,
            isExperimental: true,
            isStale: false,
            statusMessage: "UNOFFICIAL · Codex app-server limit hints · token handled by Codex CLI",
            model: plan,
            events: []
        )
    }

    private struct CodexAppServerWindowEntry {
        var path: String
        var dictionary: [String: Any]
    }

    private func firstCodexAppServerWindow(in dictionary: [String: Any], keys: [String]) -> (key: String, dictionary: [String: Any])? {
        for key in keys {
            if let value = dictionary[key] as? [String: Any] {
                return (key, value)
            }
        }
        return nil
    }

    private func codexAppServerRateLimitWindows(from object: [String: Any]) -> (fiveHour: LimitWindow?, weekly: LimitWindow?) {
        let containers = [
            dictionary(object["rateLimits"]),
            dictionary(object["rate_limits"]),
            dictionary(object["rate_limit"]),
            dictionary(object["rateLimitsByLimitId"]),
            dictionary(object["limits"]),
            dictionary(object["windows"]),
            dictionary(object["quota"]),
            dictionary(object["quotas"]),
            dictionary(value(object, path: "account.rateLimits")),
            dictionary(value(object, path: "account.rate_limits")),
            dictionary(value(object, path: "status.rateLimits")),
            dictionary(value(object, path: "result.rateLimits")),
            dictionary(value(object, path: "result.rate_limits")),
            dictionary(value(object, path: "params.rateLimits")),
            dictionary(value(object, path: "params.rate_limits")),
            object
        ].compactMap { $0 }

        for container in containers {
            let fiveHourEntry = firstCodexAppServerWindow(in: container, keys: [
                "primary", "primary_window", "primaryWindow",
                "five_hour", "fiveHour", "fivehour", "5h",
                "short", "session", "session_window", "sessionWindow",
                "hourly", "hour_5", "fiveHourWindow"
            ])
            let weeklyEntry = firstCodexAppServerWindow(in: container, keys: [
                "secondary", "secondary_window", "secondaryWindow",
                "weekly", "week", "seven_day", "sevenDay", "7d",
                "long", "week_window", "weekWindow",
                "daily", "daily_window", "dailyWindow"
            ])
            let fiveHour = codexWebWindow(
                from: fiveHourEntry?.dictionary,
                kind: .fiveHour,
                confidence: .high,
                providerWindowID: codexProviderWindowID(from: fiveHourEntry?.dictionary, fallback: fiveHourEntry?.key)
            )
            let weekly = codexWebWindow(
                from: weeklyEntry?.dictionary,
                kind: .weekly,
                confidence: .high,
                providerWindowID: codexProviderWindowID(from: weeklyEntry?.dictionary, fallback: weeklyEntry?.key)
            )
            if fiveHour != nil || weekly != nil {
                return (fiveHour, weekly)
            }
        }

        var entries: [CodexAppServerWindowEntry] = []
        for container in containers {
            collectCodexAppServerWindowEntries(from: container, path: "", entries: &entries)
        }

        var fiveHour = bestCodexAppServerWindow(from: entries, kind: .fiveHour)
            .flatMap { entry in
                codexWebWindow(
                    from: entry.dictionary,
                    kind: .fiveHour,
                    confidence: .high,
                    providerWindowID: codexProviderWindowID(from: entry.dictionary, fallback: entry.path)
                )
            }
        var weekly = bestCodexAppServerWindow(from: entries, kind: .weekly)
            .flatMap { entry in
                codexWebWindow(
                    from: entry.dictionary,
                    kind: .weekly,
                    confidence: .high,
                    providerWindowID: codexProviderWindowID(from: entry.dictionary, fallback: entry.path)
                )
            }

        let entriesWithMinutes = entries.compactMap { entry -> (Int, CodexAppServerWindowEntry)? in
            guard let minutes = codexWindowMinutes(from: entry.dictionary) else { return nil }
            return (minutes, entry)
        }.sorted { $0.0 < $1.0 }
        if fiveHour == nil, let entry = entriesWithMinutes.first(where: { $0.0 <= 6 * 60 })?.1 {
            fiveHour = codexWebWindow(from: entry.dictionary, kind: .fiveHour, confidence: .high, providerWindowID: codexProviderWindowID(from: entry.dictionary, fallback: entry.path))
        }
        if weekly == nil, let entry = entriesWithMinutes.last(where: { $0.0 >= 24 * 60 })?.1 {
            weekly = codexWebWindow(from: entry.dictionary, kind: .weekly, confidence: .high, providerWindowID: codexProviderWindowID(from: entry.dictionary, fallback: entry.path))
        }
        if fiveHour == nil, entries.count == 1 {
            fiveHour = codexWebWindow(from: entries[0].dictionary, kind: .fiveHour, confidence: .high, providerWindowID: codexProviderWindowID(from: entries[0].dictionary, fallback: entries[0].path))
        }
        if weekly == nil, entries.count >= 2 {
            weekly = codexWebWindow(from: entries[entries.count - 1].dictionary, kind: .weekly, confidence: .high, providerWindowID: codexProviderWindowID(from: entries[entries.count - 1].dictionary, fallback: entries[entries.count - 1].path))
        }
        return (fiveHour, weekly)
    }

    private func collectCodexAppServerWindowEntries(from value: Any?, path: String, entries: inout [CodexAppServerWindowEntry]) {
        if let dictionary = dictionary(value) {
            let keys = Set(dictionary.keys.map { $0.lowercased() })
            let hasWindowFields = !keys.intersection([
                "used_percent", "used_percentage", "usedpercent", "used",
                "remaining_percent", "remaining_percentage", "remainingpercent", "remaining",
                "window_minutes", "windowminutes", "limit_window_minutes", "windowdurationmins", "window_duration_mins", "duration_minutes",
                "resets_at", "reset_at", "resetat", "reset_after_seconds",
                "used_requests", "usedrequests", "max_requests", "maxrequests",
                "used_tokens", "usedtokens", "max_tokens", "maxtokens",
                "request_count", "requestcount", "consumed", "consumed_requests",
                "current_usage", "used_count", "current"
            ]).isEmpty
            if hasWindowFields {
                entries.append(CodexAppServerWindowEntry(path: path, dictionary: dictionary))
            }
            for (key, child) in dictionary {
                let childPath = path.isEmpty ? key : "\(path).\(key)"
                collectCodexAppServerWindowEntries(from: child, path: childPath, entries: &entries)
            }
        } else if let array = value as? [Any] {
            for (index, child) in array.enumerated() {
                collectCodexAppServerWindowEntries(from: child, path: "\(path)[\(index)]", entries: &entries)
            }
        }
    }

    private func bestCodexAppServerWindow(from entries: [CodexAppServerWindowEntry], kind: LimitWindowKind) -> CodexAppServerWindowEntry? {
        entries
            .map { entry -> (score: Int, entry: CodexAppServerWindowEntry) in
                let path = entry.path.lowercased()
                let minutes = codexWindowMinutes(from: entry.dictionary)
                var score = 0
                switch kind {
                case .fiveHour:
                    if ["primary", "5h", "five", "short", "session"].contains(where: { path.contains($0) }) { score += 100 }
                    if let minutes, minutes <= 6 * 60 { score += 50 }
                case .weekly:
                    if ["secondary", "week", "weekly", "7d", "seven", "long"].contains(where: { path.contains($0) }) { score += 100 }
                    if let minutes, minutes >= 24 * 60 { score += 50 }
                case .monthly:
                    if ["month", "monthly", "30d"].contains(where: { path.contains($0) }) { score += 100 }
                    if let minutes, minutes >= 28 * 24 * 60 { score += 50 }
                case .dailyRequests:
                    if path.contains("daily") { score += 100 }
                }
                return (score, entry)
            }
            .filter { $0.score > 0 }
            .max { $0.score < $1.score }?
            .entry
    }

    private func codexWindowMinutes(from dictionary: [String: Any]) -> Int? {
        intValue(
            dictionary["window_minutes"] ??
                dictionary["windowMinutes"] ??
                dictionary["limit_window_minutes"] ??
                dictionary["windowDurationMins"] ??
                dictionary["window_duration_mins"] ??
                dictionary["duration_minutes"]
        )
    }

    private func codexProviderWindowID(from dictionary: [String: Any]?, fallback: String?) -> String? {
        let idKeys = ["provider_window_id", "providerWindowID", "window_id", "windowId", "limit_id", "limitId", "id", "name", "key"]
        if let dictionary {
            for key in idKeys {
                if let value = stringValue(dictionary[key])?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
                    return value
                }
            }
        }
        return fallback?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func firstString(in dictionary: [String: Any], keys: [String]) -> String? {
        for key in keys {
            if let value = stringValue(dictionary[key]), !value.isEmpty { return value }
        }
        return nil
    }

    private func firstStringRecursively(in object: Any, keys: [String]) -> String? {
        let normalizedKeys = Set(keys.map { $0.lowercased() })
        if let dictionary = dictionary(object) {
            for (key, value) in dictionary where normalizedKeys.contains(key.lowercased()) {
                if let value = stringValue(value), !value.isEmpty { return value }
            }
            for value in dictionary.values {
                if let nested = firstStringRecursively(in: value, keys: keys) {
                    return nested
                }
            }
            return nil
        }
        if let array = object as? [Any] {
            for value in array {
                if let nested = firstStringRecursively(in: value, keys: keys) {
                    return nested
                }
            }
        }
        return nil
    }

    private func redactedCodexStatusDetail(_ message: String) -> String {
        TokenPilotPrivacyRedactor.redact(message)
    }

    private func codexWebWindow(from value: Any?, kind: LimitWindowKind, confidence: DataConfidence, providerWindowID: String? = nil) -> LimitWindow? {
        guard let payload = dictionary(value) else { return nil }

        let usedPercentKeys: [String] = [
            "used_percent", "used_percentage", "usedPercent", "usedpercent",
            "percent", "usage_percent", "usagePercent",
            "consumed_percent", "consumedPercent"
        ]
        let remainingPercentKeys: [String] = [
            "remaining_percent", "remaining_percentage", "remainingPercent", "remainingpercent"
        ]
        let usedRawKeys: [String] = [
            "used", "used_requests", "usedRequests",
            "used_tokens", "usedTokens",
            "requests_used", "requestsUsed",
            "request_count", "requestCount",
            "consumed", "consumed_requests", "consumedTokens",
            "current_usage", "currentUsage",
            "used_count", "usedCount", "current",
            "input_tokens", "inputTokens",
            "prompt_tokens", "promptTokens"
        ]
        let remainingRawKeys: [String] = [
            "remaining", "remaining_requests", "remainingRequests",
            "remaining_tokens", "remainingTokens"
        ]
        let limitRawKeys: [String] = [
            "limit", "max",
            "max_requests", "maxRequests",
            "max_tokens", "maxTokens",
            "request_limit", "requestLimit",
            "limit_requests", "limitRequests",
            "capacity", "quota", "total",
            "total_requests", "totalRequests",
            "total_tokens", "totalTokens",
            "max_input_tokens", "maxInputTokens"
        ]

        let usedValue = codexWebPercentValue(firstCodexWebValue(in: payload, keys: usedPercentKeys))
        let remainingPercentValue = codexWebPercentValue(firstCodexWebValue(in: payload, keys: remainingPercentKeys))
        let usedFromRawCounts = codexWebUsedPercent(
            dictionary: payload,
            usedKeys: usedRawKeys,
            limitKeys: limitRawKeys
        )
        let usedFromRemainingRawCounts = codexWebUsedPercentFromRemaining(
            dictionary: payload,
            remainingKeys: remainingRawKeys,
            limitKeys: limitRawKeys
        )

        var used = usedValue
        if used == nil, let remainingPercentValue {
            used = min(max(100 - remainingPercentValue, 0), 100)
        }
        if used == nil {
            used = usedFromRawCounts
        }
        if used == nil {
            used = usedFromRemainingRawCounts
        }

        let durationMinutes = codexWindowMinutes(from: payload)
        let resetAt = codexWebResetAt(from: payload)
        if let resetAt, resetAt <= now() {
            return nil
        }
        guard used != nil || resetAt != nil else { return nil }
        return LimitWindow(kind: kind, usedPercent: used, resetAt: resetAt, confidence: confidence, providerWindowID: providerWindowID, durationMinutes: durationMinutes)
    }

    private func firstCodexWebValue(in dictionary: [String: Any], keys: [String]) -> Any? {
        for key in keys {
            if let value = dictionary[key] {
                return value
            }
        }
        return nil
    }

    private func codexWebResetAt(from dictionary: [String: Any]) -> Date? {
        let resetDateKeys: [String] = [
            "reset_at", "resets_at", "resetAt", "resetsAt",
            "reset_at_time", "resetAtTime"
        ]
        for key in resetDateKeys {
            if let date = dateValue(dictionary[key]) {
                return date
            }
        }

        let resetAfterKeys: [String] = ["reset_after_seconds", "resetAfterSeconds"]
        for key in resetAfterKeys {
            if let seconds = intValue(dictionary[key]) {
                return now().addingTimeInterval(TimeInterval(max(seconds, 0)))
            }
        }
        return nil
    }

    private func codexWebUsedPercent(dictionary: [String: Any], usedKeys: [String], limitKeys: [String]) -> Int? {
        guard let used = codexWebRawValue(from: dictionary, keys: usedKeys),
              let limit = codexWebRawValue(from: dictionary, keys: limitKeys),
              limit > 0 else {
            return nil
        }
        return min(max(Int(bounded: (used / limit * 100).rounded()), 0), 100)
    }

    private func codexWebUsedPercentFromRemaining(dictionary: [String: Any], remainingKeys: [String], limitKeys: [String]) -> Int? {
        guard let remaining = codexWebRawValue(from: dictionary, keys: remainingKeys),
              let limit = codexWebRawValue(from: dictionary, keys: limitKeys),
              limit > 0 else {
            return nil
        }
        let used = max(limit - remaining, 0)
        return min(max(Int(bounded: (used / limit * 100).rounded()), 0), 100)
    }

    private func codexWebRawValue(from dictionary: [String: Any], keys: [String]) -> Double? {
        let value: Any = dictionary
        return codexWebRawValue(from: value, keys: keys)
    }

    private func codexWebRawValue(from object: Any, keys: [String]) -> Double? {
        if let dictionary = object as? [String: Any] {
            let keySet = Set(keys.map { $0.lowercased() })
            for (key, value) in dictionary {
                if keySet.contains(key.lowercased()), let numeric = codexWebNumericValue(value) {
                    return numeric
                }
            }
            for value in dictionary.values {
                if let nested = codexWebRawValue(from: value, keys: keys) {
                    return nested
                }
            }
            return nil
        }
        if let array = object as? [Any] {
            for value in array {
                if let nested = codexWebRawValue(from: value, keys: keys) {
                    return nested
                }
            }
            return nil
        }
        return nil
    }

    private func codexWebNumericValue(_ value: Any) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let double = value as? Double { return double }
        if let float = value as? Float { return Double(float) }
        if let int = value as? Int { return Double(int) }
        if let string = value as? String {
            return Double(string.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "%", with: ""))
        }
        return nil
    }

    private func codexWebPercentValue(_ value: Any?) -> Int? {
        let raw: Double?
        if let number = value as? NSNumber {
            raw = number.doubleValue
        } else if let double = value as? Double {
            raw = double
        } else if let int = value as? Int {
            raw = Double(int)
        } else if let string = value as? String {
            raw = Double(string.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "%", with: ""))
        } else {
            raw = nil
        }
        guard let raw else { return nil }
        // `< 1`, not `<= 1`: an integer 1 means one percent used. Read as the fraction 1.0 it
        // rescaled a window that had just reset to 100% — a critical menu bar reading and a
        // "limit reached" alert for a window that was 99% free. `KiroUsageLimitsAdapter` is right.
        let percent = raw > 0 && raw < 1 ? raw * 100 : raw
        return min(max(Int(bounded: percent.rounded()), 0), 100)
    }

    private func codexWebErrorSnapshot(_ message: String) -> ProviderSnapshot {
        ProviderSnapshot(
            provider: .codex,
            confidence: .low,
            dataSource: .webUsage,
            isExperimental: true,
            statusMessage: TokenPilotPrivacyRedactor.redact(message)
        )
    }
}

// MARK: - Codex Local Session Adapter

public final class CodexLocalSessionAdapter: ProviderAdapter, Sendable {
    public let provider: Provider = .codex
    private let sessionRoots: [URL]?
    private let manualFallback: CodexManualAdapter
    private let webUsageAdapter: any ProviderAdapter
    private let environment: [String: String]
    private let currentHomeDirectory: URL
    private let additionalHomeDirectories: [URL]?
    private let maxSessionFiles: Int
    private let largeFileFullScanLimitBytes: UInt64
    private let largeFileTailBytes: UInt64
    private let makeUsageProbe: (@Sendable () -> CodexOAuthUsageProbe)?
    private let incrementalReader = CodexIncrementalSessionReader()

    /// Matches the freshness the capacity pipeline already applies to Codex's windows
    /// (`maximumAge: 15 * 60`) and the threshold its sibling local-log adapters use.
    static let sessionStaleThreshold: TimeInterval = 15 * 60

    public init(sessionRoots: [URL]? = nil, manualFallback: CodexManualAdapter = CodexManualAdapter(), webUsageAdapter: any ProviderAdapter = CodexWebUsageAdapter(appServerClient: CodexAppServerRateLimitProcessClient(), allowLegacyDirectHTTP: false), makeUsageProbe: (@Sendable () -> CodexOAuthUsageProbe)? = nil) {
        self.sessionRoots = sessionRoots
        self.manualFallback = manualFallback
        self.webUsageAdapter = webUsageAdapter
        self.makeUsageProbe = makeUsageProbe
        self.environment = ProcessInfo.processInfo.environment
        self.currentHomeDirectory = FileManager.default.homeDirectoryForCurrentUser
        self.additionalHomeDirectories = nil
        self.maxSessionFiles = 160
        self.largeFileFullScanLimitBytes = 64 * 1_024 * 1_024
        self.largeFileTailBytes = 4 * 1_024 * 1_024
    }

    public init(
        sessionRoots: [URL]? = nil,
        manualFallback: CodexManualAdapter = CodexManualAdapter(),
        webUsageAdapter: any ProviderAdapter = CodexWebUsageAdapter(appServerClient: CodexAppServerRateLimitProcessClient(), allowLegacyDirectHTTP: false),
        environment: [String: String],
        currentHomeDirectory: URL,
        additionalHomeDirectories: [URL]? = nil,
        maxSessionFiles: Int = 160,
        largeFileFullScanLimitBytes: UInt64 = 64 * 1_024 * 1_024,
        largeFileTailBytes: UInt64 = 4 * 1_024 * 1_024,
        makeUsageProbe: (@Sendable () -> CodexOAuthUsageProbe)? = nil
    ) {
        self.sessionRoots = sessionRoots
        self.manualFallback = manualFallback
        self.webUsageAdapter = webUsageAdapter
        self.makeUsageProbe = makeUsageProbe
        self.environment = environment
        self.currentHomeDirectory = currentHomeDirectory
        self.additionalHomeDirectories = additionalHomeDirectories
        self.maxSessionFiles = max(maxSessionFiles, 1)
        self.largeFileFullScanLimitBytes = max(largeFileFullScanLimitBytes, 1_024)
        self.largeFileTailBytes = max(largeFileTailBytes, 1_024)
    }

    public func snapshot(settings: AppSettings) async -> ProviderSnapshot {
        await snapshot(settings: settings, now: Date())
    }

    /// `now` is injectable so a test can fix the day: "today" starts at local midnight, and a
    /// session written minutes earlier falls into yesterday when the suite runs just after it.
    func snapshot(settings: AppSettings, now: Date) async -> ProviderSnapshot {
        guard settings.codexEnabled else {
            return ProviderSnapshot(provider: .codex, confidence: .low, statusMessage: "Disabled")
        }

        if settings.codexManual.webConnectorEnabled {
            let webSnapshot = await webUsageAdapter.snapshot(settings: settings)
            let localSnapshot = await readLocalSessionSnapshot(settings: settings, now: now, includeManualFallback: false)
            let fused = SnapshotFusionService.fuseCodex(web: webSnapshot, local: localSnapshot)
            if fused.fiveHour == nil && fused.weekly == nil && fused.events.isEmpty && settings.codexManual.webSnapshotEnabled {
                return await manualFallback.snapshot(settings: settings)
            }
            return fused
        }

        if settings.codexManual.webSnapshotEnabled {
            return await manualFallback.snapshot(settings: settings)
        }

        return await readLocalSessionSnapshot(settings: settings, now: now, includeManualFallback: true)
            ?? ProviderSnapshot(provider: .codex, confidence: .low, dataSource: .unknown, statusMessage: "No Codex session data yet")
    }

    private func readLocalSessionSnapshot(settings: AppSettings, now: Date, includeManualFallback: Bool) async -> ProviderSnapshot? {
        let resolution = ProviderSourceAccess.resolve(
            provider: .codex,
            settings: settings,
            defaults: sessionRoots ?? defaultCodexSessionRoots()
        )
        defer { resolution.release() }
        guard !resolution.needsUserGrant else {
            if !includeManualFallback { return nil }
            return ProviderSnapshot(
                provider: .codex,
                confidence: .low,
                dataSource: .unknown,
                statusMessage: "Choose the Codex folder to grant access"
            )
        }
        let roots = resolution.roots
        let allFiles = candidateFiles(in: roots, allowedExtensions: ["jsonl"], maxFiles: maxSessionFiles * 3)
        let calendar = Calendar.current
        let todayStart = calendar.startOfDay(for: now)
        let retentionStart = calendar.date(byAdding: .day, value: -44, to: todayStart) ?? todayStart
        let files = relevantCodexSessionFiles(from: allFiles, now: now)
        guard !files.isEmpty else {
            return includeManualFallback ? await manualFallback.snapshot(settings: settings) : nil
        }

        incrementalReader.retainOnly(Set(files))

        var events: [UsageEvent] = []
        var emittedGlobalEventKeys = Set<String>()
        var latestRateLimits: CodexRateLimitSnapshot?
        var latestModel: String?
        for file in files where !isForbiddenCredentialPath(file) {
            let parsed = parseSessionFile(file, retentionCutoff: retentionStart, now: now)
            for parsedEvent in parsed.usageEvents {
                guard emittedGlobalEventKeys.insert(parsedEvent.dedupeKey).inserted else { continue }
                events.append(parsedEvent.event)
            }
            if latestModel == nil, let model = parsed.latestModel {
                latestModel = model
            }
            if let candidate = parsed.latestRateLimits,
               latestRateLimits == nil || candidate.timestamp > latestRateLimits!.timestamp {
                latestRateLimits = candidate
            }
        }

        let manual = includeManualFallback ? await manualFallback.snapshot(settings: settings) : nil
        guard !events.isEmpty || latestRateLimits?.fiveHour != nil || latestRateLimits?.weekly != nil else {
            return manual
        }

        events.sort { $0.timestamp < $1.timestamp }
        let todayEvents = events.filter { calendar.isDate($0.timestamp, inSameDayAs: now) }
        let newestEvent = events.map(\.timestamp).max()
        let newest = [newestEvent, latestRateLimits?.timestamp].compactMap { $0 }.max() ?? now
        let model = events.reversed().first { $0.model?.isEmpty == false }?.model ?? latestModel ?? manual?.model
        let isStale = now.timeIntervalSince(newest) > Self.sessionStaleThreshold

        return ProviderSnapshot(
            provider: .codex,
            updatedAt: newest,
            fiveHour: latestRateLimits?.fiveHour ?? manual?.fiveHour,
            weekly: latestRateLimits?.weekly ?? manual?.weekly,
            todayTokens: todayEvents.reduce(0) { $0 + $1.totalTokens },
            todayCacheReadTokens: todayEvents.reduce(0) { $0 + $1.cacheReadTokens },
            confidence: .medium,
            dataSource: .localLog,
            isExperimental: true,
            // Every sibling local-log adapter derives this; Codex alone had it hardcoded to false,
            // so a Codex card read from a session log two hours old still said "Connected" with no
            // stale marker, while Claude, Kiro, opencode and Grok all showed one. A five-hour window
            // that was full two hours ago may have reset since, and presenting it as current
            // provider-reported quota is the one claim this app does not make.
            isStale: isStale,
            statusMessage: isStale
                ? "STALE · no Codex activity in 15 minutes"
                : ((latestRateLimits?.fiveHour != nil || latestRateLimits?.weekly != nil)
                    ? "Codex rate limits · provider-reported · local Codex session log"
                    : "EXPERIMENTAL · local Codex log · not web quota"),
            model: model,
            events: events
        )
    }

    public func refresh(settings: AppSettings, now: Date) async -> ProviderRefreshResult {
        guard settings.codexEnabled else {
            let snapshot = ProviderSnapshot(provider: .codex, updatedAt: now, confidence: .low, statusMessage: "Disabled")
            return ProviderRefreshResult(
                snapshot: snapshot,
                typedErrors: [CapacityRefreshError(provider: .codex, category: .disabled, code: "providerDisabled", redactedMessage: "Codex is disabled.")],
                observedAt: now
            )
        }

        if settings.codexManual.webConnectorEnabled,
           let refreshAdapter = webUsageAdapter as? any ProviderRefreshAdapter {
            let webResult = await refreshAdapter.refresh(settings: settings, now: now)
            let localSnapshot = await readLocalSessionSnapshot(settings: settings, now: now, includeManualFallback: false)
            let fused = SnapshotFusionService.fuseCodex(web: webResult.snapshot, local: localSnapshot)
            let observations = !webResult.capacityObservations.isEmpty
                ? webResult.capacityObservations
                : CapacityObservationFactory.observations(from: fused, settings: settings, observedAt: fused.updatedAt)
            return ProviderRefreshResult(
                snapshot: fused,
                capacityObservations: observations,
                typedErrors: webResult.typedErrors,
                observedAt: max(webResult.observedAt, fused.updatedAt)
            )
        }

        let snapshot = await snapshot(settings: settings, now: now)
        var merged = snapshot
        var probeErrors: [CapacityRefreshError] = []

        if settings.codexUsageProbeEnabled, let makeProbe = makeUsageProbe {
            switch await makeProbe().probe(settings: settings) {
            case .success(let reading):
                if let five = reading.fiveHourUsedPercent {
                    merged.fiveHour = LimitWindow(
                        kind: .fiveHour,
                        usedPercent: five,
                        resetAt: reading.fiveHourResetAt,
                        confidence: .low,
                        providerWindowID: "codex-oauth-experimental"
                    )
                }
                if let seven = reading.sevenDayUsedPercent {
                    merged.weekly = LimitWindow(
                        kind: .weekly,
                        usedPercent: seven,
                        resetAt: reading.sevenDayResetAt,
                        confidence: .low,
                        providerWindowID: "codex-oauth-experimental"
                    )
                }
                if reading.fiveHourUsedPercent != nil || reading.sevenDayUsedPercent != nil {
                    merged.confidence = .low
                    merged.isExperimental = true
                    merged.isStale = false
                    merged.updatedAt = now
                    merged.statusMessage = "EXPERIMENTAL · UNOFFICIAL · Codex OAuth usage"
                }
            case .failure(let reason):
                probeErrors.append(experimentalProbeError(provider: .codex, prefix: "codexProbe", reason: reason))
            }
        }

        let observedAt = merged.updatedAt
        return ProviderRefreshResult(
            snapshot: merged,
            capacityObservations: CapacityObservationFactory.observations(from: merged, settings: settings, observedAt: observedAt),
            typedErrors: CapacityObservationFactory.errors(from: merged, provider: .codex) + probeErrors,
            observedAt: observedAt
        )
    }

    private func codexLineDedupeKey(json: [String: Any], payload: [String: Any]?, info: [String: Any], rawLine: String) -> String {
        let idCandidates: [Any?] = [
            json["id"],
            json["event_id"],
            json["eventId"],
            payload?["id"],
            payload?["event_id"],
            info["id"],
            info["event_id"]
        ]
        for candidate in idCandidates {
            if let id = stringValue(candidate), !id.isEmpty {
                return "id:\(id)"
            }
        }
        return "line:\(stableLineFingerprint(rawLine))"
    }

    private func stableLineFingerprint(_ rawLine: String) -> String {
        let seed: UInt64 = 1_461_168_601_842_738_7903
        let prime: UInt64 = 1_099_511_628_211
        var hash = seed
        for byte in rawLine.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* prime
        }
        return String(format: "%016llx", hash)
    }

    private func relevantCodexSessionFiles(from files: [URL], now: Date) -> [URL] {
        let cutoff = now.addingTimeInterval(-45 * 24 * 60 * 60)
        return files
            .filter { (fileModificationDate($0) ?? .distantPast) >= cutoff }
            .prefix(maxSessionFiles)
            .map { $0 }
    }

    private func parseSessionFile(_ file: URL, retentionCutoff: Date, now: Date) -> CodexSessionParseResult {
        let fallbackRateLimitTimestamp = fileModificationDate(file)
        let storageRetentionFloor = now.addingTimeInterval(-46 * 24 * 60 * 60)

        let rawResult = incrementalReader.parsed(
            file: file,
            largeFileFullScanLimitBytes: largeFileFullScanLimitBytes,
            largeFileTailBytes: largeFileTailBytes,
            retentionCutoff: min(retentionCutoff, storageRetentionFloor),
            now: now
        ) { line, currentModel, previousTotalUsage, emittedKeys, latestRateLimits, latestModel in
            guard let json = jsonObject(fromLine: line) else { return nil }
            let payload = dictionary(json["payload"])
            let eventType = stringValue(json["type"])
            let payloadType = stringValue(payload?["type"])
            if eventType == "turn_context" || payloadType == "turn_context" {
                currentModel = codexModel(from: [payload, dictionary(json["turn_context"]), json]) ?? currentModel
                if let currentModel { latestModel = currentModel }
                return nil
            }

            let isNestedTokenCount = eventType == "event_msg" && payloadType == "token_count"
            let isTopLevelTokenCount = eventType == "token_count"
            guard isNestedTokenCount || isTopLevelTokenCount else { return nil }
            let info = dictionary(payload?["info"]) ?? dictionary(json["info"]) ?? dictionary(json["usage"])

            let eventTimestamp = dateValue(json["timestamp"] ?? payload?["timestamp"] ?? info?["timestamp"])
            if let rateLimitJSON = dictionary(info?["rate_limits"]) ?? dictionary(payload?["rate_limits"]) ?? dictionary(json["rate_limits"]),
               let rateTimestamp = eventTimestamp ?? fallbackRateLimitTimestamp,
               let rateLimits = parseCodexRateLimits(rateLimitJSON, timestamp: rateTimestamp, now: now),
               latestRateLimits == nil || rateLimits.timestamp > latestRateLimits!.timestamp {
                latestRateLimits = rateLimits
            }

            guard let info else { return nil }

            let model = codexModel(from: [info, payload, json]) ?? currentModel
            let usage: CodexTokenUsage?
            if let last = dictionary(info["last_token_usage"]) {
                usage = CodexTokenUsage(last)
            } else if let total = dictionary(info["total_token_usage"]) {
                let current = CodexTokenUsage(total)
                if let previous = previousTotalUsage {
                    usage = current.delta(from: previous)
                } else {
                    usage = nil
                }
                previousTotalUsage = current
            } else {
                usage = nil
            }

            guard let timestamp = eventTimestamp,
                  let usage,
                  usage.totalTokens > 0 else { return nil }
            let key = codexLineDedupeKey(json: json, payload: payload, info: info, rawLine: line)
            guard emittedKeys.insert(key).inserted else { return nil }

            var event = UsageEvent(
                provider: .codex,
                model: model,
                timestamp: timestamp,
                inputTokens: usage.input,
                outputTokens: usage.output,
                cacheReadTokens: usage.cached,
                reasoningTokens: usage.reasoning,
                requestCount: 1,
                source: "codex-session-jsonl",
                dataSource: .localLog,
                // Server-reported token counts from the session log are exact, not estimates;
                // the experimental flag reflects the parsing path, not the data.
                isEstimated: false,
                isExperimental: true,
                totalTokensOverride: usage.total
            )
            event.sourceEventID = "codex:\(key)"
            latestModel = model
            return CodexParsedUsageEvent(dedupeKey: key, event: event)
        }

        let upperBound = now.addingTimeInterval(60)
        return CodexSessionParseResult(
            usageEvents: rawResult.usageEvents.filter { $0.event.timestamp >= retentionCutoff && $0.event.timestamp <= upperBound },
            latestRateLimits: rawResult.latestRateLimits,
            latestModel: rawResult.latestModel
        )
    }

    private func codexModel(from dictionaries: [[String: Any]?]) -> String? {
        for dictionary in dictionaries.compactMap({ $0 }) {
            if let model = stringValue(dictionary["model"] ?? dictionary["model_slug"] ?? dictionary["modelName"]), !model.isEmpty {
                return model
            }
            if let nested = dictionary["turn_context"] as? [String: Any],
               let model = stringValue(nested["model"]), !model.isEmpty {
                return model
            }
            if let nested = dictionary["context"] as? [String: Any],
               let model = stringValue(nested["model"]), !model.isEmpty {
                return model
            }
        }
        return nil
    }

    private func parseCodexRateLimits(_ dictionary: [String: Any], timestamp: Date, now: Date = Date()) -> CodexRateLimitSnapshot? {
        let primary = firstDictionary(in: dictionary, keys: [
            "primary", "primary_window", "primaryWindow",
            "five_hour_limit", "five_hour", "fiveHour", "fivehour", "5h",
            "short", "session", "session_window", "sessionWindow",
            "hourly", "hour_5", "fiveHourWindow"
        ])
        let secondary = firstDictionary(in: dictionary, keys: [
            "secondary", "secondary_window", "secondaryWindow",
            "weekly_limit", "weekly", "week", "seven_day", "sevenDay", "7d",
            "long", "week_window", "weekWindow",
            "daily", "daily_window", "dailyWindow"
        ])
        let fiveHour = codexLimitWindow(from: primary, fallbackKind: .fiveHour, observedAt: timestamp, now: now)
        let weekly = codexLimitWindow(from: secondary, fallbackKind: .weekly, observedAt: timestamp, now: now)
        guard fiveHour != nil || weekly != nil else { return nil }
        return CodexRateLimitSnapshot(timestamp: timestamp, fiveHour: fiveHour, weekly: weekly)
    }

    private func codexLimitWindow(from dictionary: [String: Any]?, fallbackKind: LimitWindowKind, observedAt: Date, now: Date = Date()) -> LimitWindow? {
        guard let payload = dictionary else { return nil }

        let windowMinutesKeys: [String] = ["window_minutes", "windowMinutes", "limit_window_minutes", "windowDurationMins", "window_duration_mins", "duration_minutes"]
        let usedPercentKeys: [String] = [
            "used_percent", "used_percentage", "usedPercent", "usedpercent",
            "percent", "usage_percent", "usagePercent",
            "consumed_percent", "consumedPercent"
        ]
        let remainingPercentKeys: [String] = [
            "remaining_percent", "remaining_percentage", "remainingPercent",
            "remainingpercent", "remaining"
        ]
        let usedRawKeys: [String] = [
            "used", "used_requests", "usedRequests",
            "used_tokens", "usedTokens",
            "requests_used", "requestsUsed",
            "request_count", "requestCount",
            "consumed", "consumed_requests", "consumedTokens",
            "current_usage", "currentUsage",
            "used_count", "usedCount", "current",
            "input_tokens", "inputTokens",
            "prompt_tokens", "promptTokens"
        ]
        let limitRawKeys: [String] = [
            "limit", "max",
            "max_requests", "maxRequests",
            "max_tokens", "maxTokens",
            "request_limit", "requestLimit",
            "limit_requests", "limitRequests",
            "capacity", "quota", "total",
            "total_requests", "totalRequests",
            "total_tokens", "totalTokens",
            "max_input_tokens", "maxInputTokens"
        ]

        let durationMinutes = intValue(firstCodexSessionValue(in: payload, keys: windowMinutesKeys))
        let kind: LimitWindowKind
        if let minutes = durationMinutes {
            kind = minutes >= 7 * 24 * 60 ? .weekly : .fiveHour
        } else {
            kind = fallbackKind
        }

        let usedValue = codexSessionPercentValue(firstCodexSessionValue(in: payload, keys: usedPercentKeys))
        let remainingValue = codexSessionPercentValue(firstCodexSessionValue(in: payload, keys: remainingPercentKeys))
        let usedFromRawCounts = codexSessionUsedPercent(
            dictionary: payload,
            usedKeys: usedRawKeys,
            limitKeys: limitRawKeys
        )

        var used = usedValue
        if used == nil, let remainingValue {
            used = min(max(100 - remainingValue, 0), 100)
        }
        if used == nil {
            used = usedFromRawCounts
        }

        let resetAt = codexSessionResetAt(from: payload, now: now)
        if let resetAt, resetAt <= now {
            return nil
        }
        guard used != nil || resetAt != nil else { return nil }
        // The local session log carries the same server-reported quota the app-server connector
        // returns; mark the window so the menu bar can present it as provider-reported percent.
        return LimitWindow(kind: kind, usedPercent: used, resetAt: resetAt, confidence: .medium, providerWindowID: "rate-limit", durationMinutes: durationMinutes, observedAt: observedAt)
    }

    private func firstCodexSessionValue(in dictionary: [String: Any], keys: [String]) -> Any? {
        for key in keys {
            if let value = dictionary[key] {
                return value
            }
        }
        return nil
    }

    private func codexSessionResetAt(from dictionary: [String: Any], now: Date) -> Date? {
        let resetDateKeys: [String] = [
            "resets_at", "reset_at", "resetAt", "resetsAt",
            "reset_at_time", "resetAtTime"
        ]
        for key in resetDateKeys {
            if let date = dateValue(dictionary[key]) {
                return date
            }
        }

        let resetAfterKeys: [String] = ["reset_after_seconds", "resetAfterSeconds"]
        for key in resetAfterKeys {
            if let seconds = intValue(dictionary[key]) {
                return now.addingTimeInterval(TimeInterval(max(seconds, 0)))
            }
        }
        return nil
    }

    private func codexSessionUsedPercent(dictionary: [String: Any], usedKeys: [String], limitKeys: [String]) -> Int? {
        guard let used = codexSessionRawValue(from: dictionary, keys: usedKeys),
              let limit = codexSessionRawValue(from: dictionary, keys: limitKeys),
              limit > 0 else {
            return nil
        }
        return min(max(Int(bounded: (used / limit * 100).rounded()), 0), 100)
    }

    private func codexSessionRawValue(from dictionary: [String: Any], keys: [String]) -> Double? {
        let keySet = Set(keys.map { $0.lowercased() })
        for (key, value) in dictionary {
            if keySet.contains(key.lowercased()), let numeric = codexSessionNumericValue(value) {
                return numeric
            }
        }
        for value in dictionary.values {
            if let nestedDictionary = value as? [String: Any],
               let nested = codexSessionRawValue(from: nestedDictionary, keys: keys) {
                return nested
            }
            if let array = value as? [Any] {
                for element in array {
                    guard let nestedDictionary = element as? [String: Any] else { continue }
                    if let nested = codexSessionRawValue(from: nestedDictionary, keys: keys) {
                        return nested
                    }
                }
            }
        }
        return nil
    }

    private func codexSessionPercentValue(_ value: Any?) -> Int? {
        guard let raw = value.flatMap(codexSessionNumericValue) else { return nil }
        // `< 1`, not `<= 1`: an integer 1 means one percent used. Read as the fraction 1.0 it
        // rescaled a window that had just reset to 100% — a critical menu bar reading and a
        // "limit reached" alert for a window that was 99% free. `KiroUsageLimitsAdapter` is right.
        let percent = raw > 0 && raw < 1 ? raw * 100 : raw
        return min(max(Int(bounded: percent.rounded()), 0), 100)
    }

    private func codexSessionNumericValue(_ value: Any) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let double = value as? Double { return double }
        if let float = value as? Float { return Double(float) }
        if let int = value as? Int { return Double(int) }
        if let string = value as? String {
            return Double(string.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "%", with: ""))
        }
        return nil
    }

    private func defaultCodexSessionRoots() -> [URL] {
        DefaultPathResolver(
            environment: environment,
            currentHomeDirectory: currentHomeDirectory,
            additionalHomeDirectories: additionalHomeDirectories
        )
        .resolveDefaultPaths(for: .codex)
        .filter { ["sessions", "archived_sessions"].contains($0.kind) }
        .map { URL(fileURLWithPath: $0.path, isDirectory: true) }
    }
}

private func experimentalProbeError(
    provider: Provider,
    prefix: String,
    reason: ExperimentalUsageUnavailableReason
) -> CapacityRefreshError {
    let category: CapacityRefreshErrorCategory
    switch reason {
    case .consentMissing:
        category = .disabled
    case .credentialNotFound, .credentialMalformed, .credentialExpired, .http401, .http403:
        category = .authenticationRequired
    case .timeout:
        category = .timeout
    case .cancelled:
        category = .cancelled
    case .malformedResponse:
        category = .malformedResponse
    case .http429, .httpOther, .network:
        category = .sourceUnavailable
    }
    return CapacityRefreshError(
        provider: provider,
        category: category,
        code: "\(prefix).\(reason.rawValue)",
        redactedMessage: CapacityRefreshError.probeMessage(provider, reason: reason.rawValue, language: .en)
    )
}

// MARK: - DeepSeek Balance Adapter

public protocol DeepSeekBalanceHTTPClient: Sendable {
    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

public struct URLSessionDeepSeekBalanceHTTPClient: DeepSeekBalanceHTTPClient {
    public init() {}

    public func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await TokenPilotHTTPSession.shared.data(for: TokenPilotHTTPSession.bounded(request))
        guard let httpResponse = response as? HTTPURLResponse else {
            throw DeepSeekBalanceError.invalidHTTPResponse
        }
        return (data, httpResponse)
    }
}

public enum DeepSeekBalanceError: Error, Equatable, Sendable {
    case invalidHTTPResponse
    case httpStatus(Int)
    case invalidPayload
    case unavailable
}

public struct DeepSeekBalanceParser: Sendable {
    public init() {}

    public func parse(_ data: Data, capturedAt: Date = Date()) throws -> ProviderBalance {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw DeepSeekBalanceError.invalidPayload
        }
        // DeepSeek's `is_available` means balance sufficiency, not payload validity.
        // Keep parsing `balance_infos` so zero/insufficient balances can display and alert.
        guard let infos = json["balance_infos"] as? [[String: Any]], !infos.isEmpty else {
            throw DeepSeekBalanceError.invalidPayload
        }
        let preferred = infos.first { info in
            decimalValue(info["topped_up_balance"]).map { $0 > 0 } ?? false
        } ?? infos[0]
        guard let currency = stringValue(preferred["currency"])?.trimmingCharacters(in: .whitespacesAndNewlines),
              !currency.isEmpty,
              let toppedUp = decimalValue(preferred["topped_up_balance"]) else {
            throw DeepSeekBalanceError.invalidPayload
        }
        return ProviderBalance(
            currency: currency,
            totalBalance: decimalValue(preferred["total_balance"]),
            grantedBalance: decimalValue(preferred["granted_balance"]),
            toppedUpBalance: toppedUp,
            capturedAt: capturedAt
        )
    }
}

public final class DeepSeekBalanceAdapter: ProviderAdapter, @unchecked Sendable {
    public let provider: Provider = .deepseek
    private let httpClient: any DeepSeekBalanceHTTPClient
    private let keychain: KeychainService
    private let parser: DeepSeekBalanceParser
    private let endpoint: URL
    private var lastSuccessfulBalance: ProviderBalance?

    public init(
        httpClient: any DeepSeekBalanceHTTPClient = URLSessionDeepSeekBalanceHTTPClient(),
        keychain: KeychainService = KeychainService(),
        parser: DeepSeekBalanceParser = DeepSeekBalanceParser(),
        endpoint: URL = URL(string: "https://api.deepseek.com/user/balance")!
    ) {
        self.httpClient = httpClient
        self.keychain = keychain
        self.parser = parser
        self.endpoint = endpoint
    }

    public func snapshot(settings: AppSettings) async -> ProviderSnapshot {
        guard settings.deepseekEnabled else {
            return ProviderSnapshot(provider: .deepseek, confidence: .low, statusMessage: "Disabled")
        }

        if let apiKey = try? keychain.readSecret(account: "deepseek.apiKey"), !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            do {
                var request = URLRequest(url: endpoint)
                request.httpMethod = "GET"
                request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
                request.setValue("application/json", forHTTPHeaderField: "Accept")
                let (data, response) = try await httpClient.data(for: request)
                guard (200..<300).contains(response.statusCode) else {
                    throw DeepSeekBalanceError.httpStatus(response.statusCode)
                }
                let balance = try parser.parse(data)
                lastSuccessfulBalance = balance
                return snapshot(balance: balance, confidence: .high, dataSource: .officialTelemetry, isStale: false, message: "DeepSeek balance")
            } catch {
                if let lastSuccessfulBalance {
                    return snapshot(balance: lastSuccessfulBalance, confidence: .medium, dataSource: .officialTelemetry, isStale: true, message: "DeepSeek balance stale · last successful value")
                }
                if let manual = manualBalance(settings: settings) {
                    return snapshot(balance: manual, confidence: .manual, dataSource: .manual, isStale: true, message: "DeepSeek manual fallback")
                }
                return ProviderSnapshot(provider: .deepseek, confidence: .low, dataSource: .officialTelemetry, statusMessage: "DeepSeek balance unavailable")
            }
        }

        if let manual = manualBalance(settings: settings) {
            return snapshot(balance: manual, confidence: .manual, dataSource: .manual, isStale: false, message: "DeepSeek manual fallback")
        }

        return ProviderSnapshot(provider: .deepseek, confidence: .manual, dataSource: .manual, statusMessage: "API key required")
    }
    public func refresh(settings: AppSettings, now: Date) async -> ProviderRefreshResult {
        guard settings.deepseekEnabled else {
            let snapshot = ProviderSnapshot(provider: .deepseek, updatedAt: now, confidence: .low, statusMessage: "Disabled")
            return ProviderRefreshResult(
                snapshot: snapshot,
                typedErrors: [CapacityRefreshError(provider: .deepseek, category: .disabled, code: "providerDisabled", redactedMessage: "DeepSeek is disabled.")],
                observedAt: now
            )
        }

        var savedKey: String?
        var keychainErrors: [CapacityRefreshError] = []
        do {
            savedKey = try keychain.readSecret(account: "deepseek.apiKey")
        } catch {
            keychainErrors = [.keychainReadFailed(provider: .deepseek)]
        }

        if let apiKey = savedKey, !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            do {
                var request = URLRequest(url: endpoint)
                request.httpMethod = "GET"
                request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
                request.setValue("application/json", forHTTPHeaderField: "Accept")
                let (data, response) = try await httpClient.data(for: request)
                guard (200..<300).contains(response.statusCode) else {
                    throw DeepSeekBalanceError.httpStatus(response.statusCode)
                }
                let balance = try parser.parse(data, capturedAt: now)
                lastSuccessfulBalance = balance
                let snapshot = snapshot(balance: balance, confidence: .high, dataSource: .officialTelemetry, isStale: false, message: "DeepSeek balance")
                return ProviderRefreshResult(
                    snapshot: snapshot,
                    capacityObservations: CapacityObservationFactory.observations(from: snapshot, settings: settings, observedAt: now),
                    observedAt: now
                )
            } catch {
                if let lastSuccessfulBalance {
                    let snapshot = snapshot(balance: lastSuccessfulBalance, confidence: .medium, dataSource: .officialTelemetry, isStale: true, message: "DeepSeek balance stale · last successful value")
                    return ProviderRefreshResult(
                        snapshot: snapshot,
                        typedErrors: [deepSeekRefreshError(from: error)],
                        observedAt: snapshot.updatedAt
                    )
                }
                if let manual = manualBalance(settings: settings) {
                    let snapshot = snapshot(balance: manual, confidence: .manual, dataSource: .manual, isStale: true, message: "DeepSeek manual fallback")
                    return ProviderRefreshResult(
                        snapshot: snapshot,
                        capacityObservations: CapacityObservationFactory.observations(from: snapshot, settings: settings, observedAt: snapshot.updatedAt),
                        typedErrors: [deepSeekRefreshError(from: error)],
                        observedAt: snapshot.updatedAt
                    )
                }
                let snapshot = ProviderSnapshot(provider: .deepseek, updatedAt: now, confidence: .low, dataSource: .officialTelemetry, statusMessage: "DeepSeek balance unavailable")
                return ProviderRefreshResult(
                    snapshot: snapshot,
                    typedErrors: [deepSeekRefreshError(from: error)],
                    observedAt: now
                )
            }
        }

        if let manual = manualBalance(settings: settings) {
            let snapshot = snapshot(balance: manual, confidence: .manual, dataSource: .manual, isStale: false, message: "DeepSeek manual fallback")
            return ProviderRefreshResult(
                snapshot: snapshot,
                capacityObservations: CapacityObservationFactory.observations(from: snapshot, settings: settings, observedAt: snapshot.updatedAt),
                typedErrors: keychainErrors,
                observedAt: snapshot.updatedAt
            )
        }

        guard keychainErrors.isEmpty else { return .keychainReadFailed(provider: .deepseek, now: now) }
        let snapshot = ProviderSnapshot(provider: .deepseek, updatedAt: now, confidence: .manual, dataSource: .manual, statusMessage: "API key required")
        return ProviderRefreshResult(snapshot: snapshot, observedAt: now)
    }

    private func deepSeekRefreshError(from error: Error) -> CapacityRefreshError {
        let category: CapacityRefreshErrorCategory
        let code: String
        if let balanceError = error as? DeepSeekBalanceError {
            switch balanceError {
            case .invalidHTTPResponse:
                category = .malformedResponse
                code = "deepseekInvalidHTTPResponse"
            case .httpStatus:
                category = .sourceUnavailable
                code = "deepseekHTTPStatus"
            case .invalidPayload:
                category = .malformedResponse
                code = "deepseekInvalidPayload"
            case .unavailable:
                category = .sourceUnavailable
                code = "deepseekUnavailable"
            }
        } else if error is CancellationError {
            category = .cancelled
            code = "deepseekCancelled"
        } else {
            category = .sourceUnavailable
            code = "deepseekUnavailable"
        }
        return CapacityRefreshError(provider: .deepseek, category: category, code: code, redactedMessage: "DeepSeek balance unavailable.")
    }

    private func manualBalance(settings: AppSettings) -> ProviderBalance? {
        guard settings.deepSeekBalance.manualFallbackEnabled,
              let balance = Decimal(string: settings.deepSeekBalance.manualBalanceText.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            return nil
        }
        return ProviderBalance(
            currency: settings.deepSeekBalance.manualCurrency,
            toppedUpBalance: balance,
            capturedAt: settings.deepSeekBalance.manualCapturedAt ?? Date()
        )
    }

    private func snapshot(balance: ProviderBalance, confidence: DataConfidence, dataSource: UsageDataSource, isStale: Bool, message: String) -> ProviderSnapshot {
        ProviderSnapshot(
            provider: .deepseek,
            updatedAt: balance.capturedAt,
            confidence: confidence,
            dataSource: dataSource,
            isStale: isStale,
            statusMessage: message,
            model: DeepSeekBalanceFormatter.display(balance),
            events: [],
            balance: balance
        )
    }
}

public enum DeepSeekBalanceFormatter {
    public static func display(_ balance: ProviderBalance) -> String {
        let amount = NSDecimalNumber(decimal: balance.toppedUpBalance).doubleValue
        if balance.currency.uppercased() == "USD" {
            return String(format: "$%.2f", amount)
        }
        return "\(balance.currency.uppercased()) " + String(format: "%.2f", amount)
    }
}
// MARK: - Codex Manual Adapter

public final class CodexManualAdapter: ProviderAdapter, Sendable {
    public let provider: Provider = .codex

    public init() {}

    public func snapshot(settings: AppSettings) async -> ProviderSnapshot {
        guard settings.codexEnabled else {
            return ProviderSnapshot(provider: .codex, confidence: .low, statusMessage: "Disabled")
        }

        let manual = settings.codexManual.pastedStatusOutput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? settings.codexManual
            : CodexStatusParser.safeParse(settings.codexManual.pastedStatusOutput, previous: settings.codexManual)

        let plan = manual.planLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        let notes = manual.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasPastedStatus = !manual.pastedStatusOutput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasPlan = !plan.isEmpty && plan.lowercased() != "manual"
        let hasValues = manual.fiveHourUsagePercentage > 0 || manual.weeklyUsagePercentage > 0
        let hasReset = !manual.resetTimeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasData = hasValues || hasPlan || hasReset || !notes.isEmpty || hasPastedStatus

        let hasCapturedWebSnapshot = manual.webSnapshotCapturedAt != nil
        let hasWebSnapshotEvidence = hasCapturedWebSnapshot || hasValues || manual.webTodayTokens > 0
        if manual.webSnapshotEnabled, hasWebSnapshotEvidence {
            let capturedAt = manual.webSnapshotCapturedAt ?? Date()
            let fiveHour = LimitWindow(kind: .fiveHour, usedPercent: manual.fiveHourUsagePercentage, confidence: .high)
            let weekly = LimitWindow(kind: .weekly, usedPercent: manual.weeklyUsagePercentage, confidence: .high)
            return ProviderSnapshot(
                provider: .codex,
                updatedAt: capturedAt,
                fiveHour: fiveHour,
                weekly: weekly,
                todayTokens: manual.webTodayTokens,
                confidence: .high,
                dataSource: .manual,
                isExperimental: false,
                isStale: false,
                statusMessage: "Manual web snapshot · user-entered Codex web values",
                model: hasPlan ? plan : nil,
                events: []
            )
        }

        guard hasData else {
            return ProviderSnapshot(
                provider: .codex,
                confidence: .manual,
                dataSource: .manual,
                statusMessage: "Manual mode · no data entered"
            )
        }

        let confidence = normalizedCodexConfidence(manual.confidence, hasPastedStatus: hasPastedStatus, hasValues: hasValues)
        let fiveHour = manual.fiveHourUsagePercentage > 0
            ? LimitWindow(kind: .fiveHour, usedPercent: manual.fiveHourUsagePercentage, confidence: confidence)
            : nil
        let weekly = manual.weeklyUsagePercentage > 0
            ? LimitWindow(kind: .weekly, usedPercent: manual.weeklyUsagePercentage, confidence: confidence)
            : nil
        let confidenceLabel = confidence == .low ? "Low" : "Medium"
        let mode = hasPastedStatus ? "Parsed /status" : "Manual"

        return ProviderSnapshot(
            provider: .codex,
            fiveHour: fiveHour,
            weekly: weekly,
            confidence: confidence,
            dataSource: .estimated,
            isStale: false,
            statusMessage: "\(mode) · \(confidenceLabel) confidence (est.)",
            model: hasPlan ? plan : nil,
            events: []
        )
    }

    public func parseStatusOutput(_ text: String) -> (fiveHour: LimitWindow?, weekly: LimitWindow?) {
        let parsed = CodexStatusParser.safeParse(text, previous: CodexManualSettings())
        return (
            parsed.fiveHourUsagePercentage > 0 ? LimitWindow(kind: .fiveHour, usedPercent: parsed.fiveHourUsagePercentage, confidence: parsed.confidence) : nil,
            parsed.weeklyUsagePercentage > 0 ? LimitWindow(kind: .weekly, usedPercent: parsed.weeklyUsagePercentage, confidence: parsed.confidence) : nil
        )
    }

    private func normalizedCodexConfidence(_ confidence: DataConfidence, hasPastedStatus: Bool, hasValues: Bool) -> DataConfidence {
        if confidence == .low { return .low }
        if hasPastedStatus || hasValues { return .medium }
        return .manual
    }
}

extension ClaudeStatuslineAdapter: ProviderRefreshAdapter {
    public func refresh(settings: AppSettings, now: Date) async -> ProviderRefreshResult {
        let snapshot = await snapshot(settings: settings)
        var merged = snapshot
        var probeErrors: [CapacityRefreshError] = []

        if settings.claudeUsageProbeEnabled, let makeProbe = makeUsageProbe {
            switch await makeProbe().probe(settings: settings) {
            case .success(let reading):
                if let five = reading.fiveHourUsedPercent {
                    merged.fiveHour = LimitWindow(
                        kind: .fiveHour,
                        usedPercent: five,
                        resetAt: reading.fiveHourResetAt,
                        confidence: .low,
                        providerWindowID: "claude-oauth-experimental"
                    )
                }
                if let seven = reading.sevenDayUsedPercent {
                    merged.weekly = LimitWindow(
                        kind: .weekly,
                        usedPercent: seven,
                        resetAt: reading.sevenDayResetAt,
                        confidence: .low,
                        providerWindowID: "claude-oauth-experimental"
                    )
                }
                if reading.fiveHourUsedPercent != nil || reading.sevenDayUsedPercent != nil {
                    merged.confidence = .low
                    merged.isExperimental = true
                    merged.isStale = false
                    merged.updatedAt = now
                    merged.statusMessage = "EXPERIMENTAL · UNOFFICIAL · Claude OAuth usage"
                }
            case .failure(let reason):
                probeErrors.append(experimentalProbeError(provider: provider, prefix: "claudeProbe", reason: reason))
            }
        }

        return ProviderRefreshResult(
            snapshot: merged,
            capacityObservations: CapacityObservationFactory.observations(from: merged, settings: settings, observedAt: merged.updatedAt),
            typedErrors: CapacityObservationFactory.errors(from: merged, provider: provider) + probeErrors,
            observedAt: merged.updatedAt
        )
    }
}
extension GeminiTelemetryAdapter: ProviderRefreshAdapter {}
extension CodexWebUsageAdapter: ProviderRefreshAdapter {}
extension DeepSeekBalanceAdapter: ProviderRefreshAdapter {}
extension CodexLocalSessionAdapter: ProviderRefreshAdapter {}
extension CodexManualAdapter: ProviderRefreshAdapter {}
// MARK: - Private helpers

private func fileModificationDate(_ url: URL) -> Date? {
    (try? FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date) ?? nil
}

private func isDirectory(_ url: URL) -> Bool {
    var isDirectory: ObjCBool = false
    return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
}

/// The newest `maxFiles` files under `roots`, newest first.
///
/// This used to stop walking after `maxFiles * 4` entries and sort those by modification date,
/// which ranks an arbitrary slice of the tree rather than the tree — see ``NewestFileScan``.
private func candidateFiles(in roots: [URL], allowedExtensions: Set<String>, maxFiles: Int) -> [URL] {
    NewestFileScan.newestFiles(
        in: roots.filter { !isForbiddenCredentialPath($0) },
        limit: maxFiles
    ) { file in
        allowedExtensions.contains(file.pathExtension.lowercased()) && !isForbiddenCredentialPath(file)
    }
    .files
}

private func isForbiddenCredentialPath(_ url: URL) -> Bool {
    isForbiddenCredentialPath(url, fileNameFragments: [
        "auth.json",
        "credentials",
        "credential",
        "oauth",
        "token.json",
        "cookie",
        "keychain",
        "refresh_token",
        "secret",
        "api_key",
        ".env"
    ])
}

/// Directory names that hold credentials, matched as whole path components.
private let credentialDirectoryNames: Set<String> = [
    "auth", ".auth", "oauth", ".oauth", "credentials", ".credentials",
    "secrets", ".secrets", "keychains", "cookies", "tokens"
]

/// The file name is matched by fragment; the directories above it only by whole name.
///
/// Matching fragments across the whole path dropped real usage. Claude names each project's
/// folder after the project path, so every session of a project at `…/oauth-proxy` or
/// `…/api_key_rotator` was silently skipped, and the Kiro and Command Code filters' "auth" matched
/// "author" and "authentication-service". Credential stores are files with telling names, and a
/// folder literally called `credentials` or `secrets` is still refused.
func isForbiddenCredentialPath(_ url: URL, fileNameFragments: [String]) -> Bool {
    let name = url.lastPathComponent.lowercased()
    if fileNameFragments.contains(where: { name.contains($0) }) { return true }
    return url.deletingLastPathComponent().pathComponents.contains {
        credentialDirectoryNames.contains($0.lowercased())
    }
}
