import Foundation
import SQLite3
import os

/// Minimal read-only SQLite reader used by local-store adapters.
///
/// Always `SQLITE_OPEN_READONLY`, so TokenPilot never writes a store it does not own. A database in
/// WAL mode is read with `mode=ro`, which sees the WAL; anything else is read `immutable=1`, which
/// takes no locks and creates no sidecars. WAL readers never block a writer.
///
/// `immutable=1` on a WAL database — opencode's is one — ignores the WAL entirely, so every message
/// written since the last checkpoint (up to about a thousand pages) was invisible: today's opencode
/// tokens lagged during active use, and a busy session could read as "no activity in 15 minutes".
enum TokenPilotSQLite {
    static func query(
        databasePath: String,
        sql: String,
        maxRows: Int,
        columnCount: Int
    ) -> [[String?]] {
        guard FileManager.default.fileExists(atPath: databasePath) else { return [] }
        let encoded = databasePath.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? databasePath
        let usesWAL = FileManager.default.fileExists(atPath: databasePath + "-wal")
            && FileManager.default.fileExists(atPath: databasePath + "-shm")
        if usesWAL, let rows = run(uri: "file:\(encoded)?mode=ro", sql: sql, maxRows: maxRows, columnCount: columnCount) {
            return rows
        }
        return run(uri: "file:\(encoded)?immutable=1", sql: sql, maxRows: maxRows, columnCount: columnCount) ?? []
    }

    /// Nil when the database could not be opened or the statement not prepared, so the caller can
    /// fall back to the immutable reading rather than report an empty store.
    private static func run(uri: String, sql: String, maxRows: Int, columnCount: Int) -> [[String?]]? {
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_URI
        guard sqlite3_open_v2(uri, &handle, flags, nil) == SQLITE_OK, let handle else {
            if let handle { sqlite3_close_v2(handle) }
            return nil
        }
        defer { sqlite3_close_v2(handle) }
        sqlite3_busy_timeout(handle, 250)

        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            if let statement { sqlite3_finalize(statement) }
            return nil
        }
        defer { sqlite3_finalize(statement) }

        var rows: [[String?]] = []
        while rows.count < maxRows, sqlite3_step(statement) == SQLITE_ROW {
            var row: [String?] = []
            row.reserveCapacity(columnCount)
            for column in 0..<Int32(columnCount) {
                if let text = sqlite3_column_text(statement, column) {
                    row.append(String(cString: text))
                } else {
                    row.append(nil)
                }
            }
            rows.append(row)
        }
        return rows
    }

    static func tableExists(databasePath: String, table: String) -> Bool {
        let escaped = table.replacingOccurrences(of: "'", with: "''")
        let rows = query(
            databasePath: databasePath,
            sql: "SELECT name FROM sqlite_master WHERE type='table' AND name='\(escaped)' LIMIT 1",
            maxRows: 1,
            columnCount: 1
        )
        return !rows.isEmpty
    }
}

/// Reads opencode usage from its local session store.
///
/// opencode records exact per-message token counts and a cost value, so this is measured local
/// activity, not an estimate. It publishes no subscription window, so nothing produced here may be
/// presented as provider quota.
public struct OpenCodeSessionAdapter: ProviderAdapter, Sendable {
    public var provider: Provider { .opencode }

    private let databaseURLs: [URL]?
    private let legacyMessageRoots: [URL]?
    private let staleThreshold: TimeInterval
    private let maxMessages: Int
    private let databaseCache = OpenCodeDatabaseCache.shared
    /// Lazy so the consent-gated credential read and probe request are never constructed for a
    /// default configuration.
    private let makeRateLimitObserver: (@Sendable () -> OpenCodeRateLimitObserver)?

    public init(
        databaseURLs: [URL]? = nil,
        legacyMessageRoots: [URL]? = nil,
        staleThreshold: TimeInterval = 900,
        maxMessages: Int = 4_000,
        makeRateLimitObserver: (@Sendable () -> OpenCodeRateLimitObserver)? = { OpenCodeRateLimitObserver() }
    ) {
        self.databaseURLs = databaseURLs
        self.legacyMessageRoots = legacyMessageRoots
        self.staleThreshold = staleThreshold
        self.maxMessages = max(maxMessages, 1)
        self.makeRateLimitObserver = makeRateLimitObserver
    }

    public func snapshot(settings: AppSettings) async -> ProviderSnapshot {
        await collectSnapshotWithErrors(settings: settings).snapshot
    }

    func collectSnapshotWithErrors(settings: AppSettings, now: Date = Date()) async -> (snapshot: ProviderSnapshot, typedErrors: [CapacityRefreshError]) {
        guard settings.isProviderEnabled(.opencode) else {
            return (
                ProviderSnapshot(provider: .opencode, confidence: .low, statusMessage: "Disabled"),
                []
            )
        }

        let grant = ProviderSourceAccess.resolve(
            provider: .opencode,
            settings: settings,
            defaults: []
        )
        defer { grant.release() }
        guard !grant.needsUserGrant else {
            return (
                ProviderSnapshot(
                    provider: .opencode,
                    confidence: .low,
                    dataSource: .unknown,
                    statusMessage: "Choose the opencode folder to grant access"
                ),
                []
            )
        }
        let manager = FileManager.default
        let grantedDatabases = grant.roots.flatMap { root -> [URL] in
            var isDirectory: ObjCBool = false
            guard manager.fileExists(atPath: root.path, isDirectory: &isDirectory) else { return [] }
            guard isDirectory.boolValue else { return [root] }
            return ["opencode.db", "opencode-next.db"].map { root.appendingPathComponent($0) }
        }
        let fallbackDatabases = databaseURLs ?? Self.defaultDatabaseURLs()
        let knownPaths = Set(grantedDatabases.map(\.standardizedFileURL.path))
        let databases = grantedDatabases + fallbackDatabases.filter { !knownPaths.contains($0.standardizedFileURL.path) }
        var events: [UsageEvent] = []
        var seenMessageIDs = Set<String>()
        for database in databases {
            events.append(contentsOf: readDatabaseEvents(at: database, seenMessageIDs: &seenMessageIDs))
        }

        if events.isEmpty {
            let roots = legacyMessageRoots ?? Self.defaultLegacyMessageRoots()
            events = readLegacyEvents(roots: roots)
        }

        var snapshot: ProviderSnapshot
        if events.isEmpty {
            let anySourcePresent = databases.contains { FileManager.default.fileExists(atPath: $0.path) }
            snapshot = ProviderSnapshot(
                provider: .opencode,
                confidence: .low,
                dataSource: anySourcePresent ? .localLog : .unknown,
                statusMessage: anySourcePresent ? "No opencode usage recorded yet" : "opencode session store not found"
            )
        } else {
            snapshot = Self.makeSnapshot(from: events, staleThreshold: staleThreshold, now: now)
        }

        var probeErrors: [CapacityRefreshError] = []
        if settings.openCode.rateLimitProbeEnabled,
           let observer = makeRateLimitObserver?() {
            switch await observer.observe(settings: settings, now: now) {
            case .success(let limit):
                snapshot = Self.applyingRateLimit(limit, to: snapshot)
            case .failure(let reason):
                if let error = Self.probeRefreshError(for: reason) {
                    probeErrors.append(error)
                }
            }
        }
        return (snapshot, probeErrors)
    }

    private static func probeRefreshError(for reason: OpenCodeRateLimitUnavailableReason) -> CapacityRefreshError? {
        switch reason {
        case .consentMissing, .cancelled:
            return nil
        case .unauthorized:
            return CapacityRefreshError(
                provider: .opencode,
                category: .authenticationRequired,
                code: "openCodeProbe.unauthorized",
                redactedMessage: "OpenCode Go API key was rejected (HTTP 401/403)."
            )
        case .tokenUnavailable:
            return CapacityRefreshError(
                provider: .opencode,
                category: .authenticationRequired,
                code: "openCodeProbe.tokenUnavailable",
                redactedMessage: "OpenCode Go API key not found in local store."
            )
        case .tokenExpired:
            return CapacityRefreshError(
                provider: .opencode,
                category: .authenticationRequired,
                code: "openCodeProbe.tokenExpired",
                redactedMessage: "OpenCode token expired."
            )
        case .transportFailed:
            return CapacityRefreshError(
                provider: .opencode,
                category: .sourceUnavailable,
                code: "openCodeProbe.transportFailed",
                redactedMessage: "OpenCode Go usage request failed."
            )
        case .usageUnavailable:
            return CapacityRefreshError(
                provider: .opencode,
                category: .malformedResponse,
                code: "openCodeProbe.usageUnavailable",
                redactedMessage: "OpenCode Go usage response unavailable."
            )
        }
    }

    /// Merges provider-reported quota from the official Zen/Go usage API into a local-activity
    /// snapshot. The weekly window keeps the established `rate-limit` series identity so the
    /// existing capacity pipeline recognizes it as comparable provider quota; rolling (5h) and
    /// monthly are carried as supplementary windows so the overview can show them too.
    /// opencode answers `resetsAt` for a window with nothing in it as the request time plus the
    /// window's own length — "five hours from now", and five hours from now again on the next poll.
    /// That is a horizon, not a reset: a countdown built on it reads `5h 0m` forever, and as stored
    /// evidence it makes every poll a different reading of a window that never moved. Once the window
    /// has usage in it the API reports a real instant, which is what the monthly window does at 99%.
    ///
    /// A window whose reset sits its own length ahead of the moment it was asked is therefore recorded
    /// with no reset instant. A cycle that genuinely just began looks the same for a few seconds and
    /// loses its countdown for that long; the next poll has it back.
    static func resetInstant(_ resetAt: Date?, observedAt: Date, durationMinutes: Int?) -> Date? {
        guard let resetAt, let durationMinutes, durationMinutes > 0 else { return resetAt }
        let ownLength = TimeInterval(durationMinutes * 60)
        let ahead = resetAt.timeIntervalSince(observedAt)
        return abs(ahead - ownLength) <= 5 ? nil : resetAt
    }

    public static func applyingRateLimit(_ limit: OpenCodeRateLimit, to snapshot: ProviderSnapshot) -> ProviderSnapshot {
        var updated = snapshot
        var appliedAny = false
        if let rolling = limit.rolling {
            updated.fiveHour = LimitWindow(
                kind: .fiveHour,
                usedPercent: rolling.usedPercent,
                resetAt: resetInstant(rolling.resetAt, observedAt: limit.observedAt, durationMinutes: 300),
                confidence: .high,
                providerWindowID: "opencode-go-rolling",
                durationMinutes: 300
            )
            appliedAny = true
        }
        if let weekly = limit.weekly {
            updated.weekly = LimitWindow(
                kind: .weekly,
                usedPercent: weekly.usedPercent,
                // Through the same horizon filter as the other two windows: an empty weekly window
                // otherwise counted down "7d" forever and stored a new reading on every poll. The
                // length is passed only here — setting `durationMinutes` on the window would rename
                // the `rate-limit` series and orphan its history.
                resetAt: resetInstant(weekly.resetAt, observedAt: limit.observedAt, durationMinutes: 10_080),
                confidence: .high,
                providerWindowID: "rate-limit"
            )
            appliedAny = true
        }
        if let monthly = limit.monthly {
            updated.monthly = LimitWindow(
                kind: .monthly,
                usedPercent: monthly.usedPercent,
                resetAt: resetInstant(monthly.resetAt, observedAt: limit.observedAt, durationMinutes: 43_200),
                confidence: .high,
                providerWindowID: "opencode-go-monthly",
                durationMinutes: 43_200
            )
            appliedAny = true
        }
        guard appliedAny else { return snapshot }
        updated.confidence = .high
        updated.isStale = false
        updated.updatedAt = limit.observedAt
        updated.statusMessage = "Provider-reported usage"
        return updated
    }

    public static func makeSnapshot(from rawEvents: [UsageEvent], staleThreshold: TimeInterval, now: Date = Date()) -> ProviderSnapshot {
        // Events arrive source-deduplicated: the database path dedups by real message id across
        // databases and the legacy path by file, so no content-based pass can drop real usage here.
        let events = rawEvents.sorted { $0.timestamp < $1.timestamp }
        let calendar = Calendar.current
        let todayEvents = events.filter { calendar.isDate($0.timestamp, inSameDayAs: now) }
        let todayTokens = todayEvents.reduce(0) { $0 + $1.totalTokens }
        let todayCacheReadTokens = todayEvents.reduce(0) { $0 + $1.cacheReadTokens }
        let todayCost = todayEvents.compactMap(\.estimatedCostUSD).reduce(Decimal(0), +)
        let newest = events.map(\.timestamp).max() ?? Date.distantPast
        let isStale = now.timeIntervalSince(newest) > staleThreshold
        let retainedStart = calendar.date(byAdding: .day, value: -44, to: calendar.startOfDay(for: now)) ?? now
        let retained = events.filter { $0.timestamp >= retainedStart }
        let model = retained.reversed().first { $0.model?.isEmpty == false }?.model

        return ProviderSnapshot(
            provider: .opencode,
            updatedAt: newest,
            todayTokens: todayTokens,
            todayCacheReadTokens: todayCacheReadTokens,
            todayCostUSD: todayCost > 0 ? todayCost : nil,
            confidence: isStale ? .medium : .high,
            dataSource: .localLog,
            isStale: isStale,
            statusMessage: isStale ? "STALE · no opencode activity in 15 minutes" : "Local session store · no quota window",
            model: model,
            events: retained,
            balance: todayCost > 0 ? ProviderBalance(
                currency: "USD",
                toppedUpBalance: todayCost,
                capturedAt: newest
            ) : nil
        )
    }

    // MARK: - SQLite sources

    private func readDatabaseEvents(at url: URL, seenMessageIDs: inout Set<String>) -> [UsageEvent] {
        guard FileManager.default.fileExists(atPath: url.path), !isForbiddenOpenCodePath(url) else { return [] }

        let now = Date()
        let cutoff = Self.retentionCutoffMilliseconds(now: now)
        let signature = OpenCodeFileSignature.capture(databaseURL: url)
        let cachedEntry = databaseCache.entry(for: url)

        if let cachedEntry, cachedEntry.signature == signature {
            var unchangedEvents: [UsageEvent] = []
            unchangedEvents.reserveCapacity(cachedEntry.eventsByID.count)
            for event in cachedEntry.eventsByID.values where Int64(event.timestamp.timeIntervalSince1970 * 1_000) >= cutoff {
                if let sourceID = event.sourceEventID {
                    let rawID = sourceID.hasPrefix("opencode:") ? String(sourceID.dropFirst("opencode:".count)) : sourceID
                    guard seenMessageIDs.insert(rawID).inserted else { continue }
                }
                unchangedEvents.append(event)
            }
            return unchangedEvents
        }

        // v2 (`opencode-next.db`) moved per-message rows into `session_message`; v1 keeps `message`.
        let candidateTables: [String]
        if let cachedEntry, cachedEntry.signature.inode == signature.inode, !cachedEntry.table.isEmpty {
            candidateTables = [cachedEntry.table]
        } else {
            candidateTables = ["session_message", "message"].filter {
                TokenPilotSQLite.tableExists(databasePath: url.path, table: $0)
            }
        }

        for table in candidateTables {
            let sessionLabels = Self.sessionLabels(databasePath: url.path)
            let sessionColumn: String?
            if let cachedEntry, cachedEntry.table == table, cachedEntry.signature.inode == signature.inode {
                sessionColumn = cachedEntry.sessionColumn
            } else {
                sessionColumn = Self.sessionColumnName(databasePath: url.path, table: table)
            }

            let isIncremental = cachedEntry != nil
                && cachedEntry?.table == table
                && cachedEntry?.signature.inode == signature.inode
                && (cachedEntry?.lastTimeCreatedMs ?? 0) > 0

            let queryResult = readMessageEvents(
                at: url,
                table: table,
                sessionColumn: sessionColumn,
                sessionLabels: sessionLabels,
                cutoffMilliseconds: cutoff,
                incrementalSinceTimeMs: isIncremental ? cachedEntry?.lastTimeCreatedMs : nil,
                incrementalSinceRowID: isIncremental ? cachedEntry?.lastRowID : nil
            )

            var mergedByID = isIncremental ? (cachedEntry?.eventsByID ?? [:]) : [:]
            mergedByID = mergedByID.filter { _, event in
                Int64(event.timestamp.timeIntervalSince1970 * 1_000) >= cutoff
            }
            for (rawID, event) in queryResult.events {
                mergedByID[rawID] = event
            }
            if mergedByID.isEmpty, !isIncremental {
                continue
            }

            let updatedEntry = OpenCodeDatabaseCache.Entry(
                signature: signature,
                table: table,
                sessionColumn: sessionColumn,
                lastTimeCreatedMs: max(cachedEntry?.lastTimeCreatedMs ?? 0, queryResult.maxTimeCreatedMs),
                lastRowID: max(cachedEntry?.lastRowID ?? 0, queryResult.maxRowID),
                eventsByID: mergedByID
            )
            databaseCache.store(updatedEntry, for: url)

            var emitted: [UsageEvent] = []
            emitted.reserveCapacity(mergedByID.count)
            for (rawID, event) in mergedByID where seenMessageIDs.insert(rawID).inserted {
                emitted.append(event)
            }
            return emitted
        }
        return []
    }

    private struct MessageQueryResult {
        var events: [(rawID: String, event: UsageEvent)]
        var maxTimeCreatedMs: Int64
        var maxRowID: Int64
    }

    /// Reads message rows within the 44-day retention window and extracts token/cost fields in
    /// SQL (`json_extract`). Subsequent refreshes query only newly appended rows (`rowid > lastRowID`
    /// or recent `time_created`) instead of rescanning multi-gigabyte stores from scratch.
    private func readMessageEvents(
        at url: URL,
        table: String,
        sessionColumn: String?,
        sessionLabels: [String: String],
        cutoffMilliseconds: Int64,
        incrementalSinceTimeMs: Int64?,
        incrementalSinceRowID: Int64?
    ) -> MessageQueryResult {
        var columns = [
            "rowid",
            "id",
            "time_created",
            "json_extract(data, '$.tokens.input')",
            "json_extract(data, '$.tokens.output')",
            "json_extract(data, '$.tokens.reasoning')",
            "json_extract(data, '$.tokens.cache.read')",
            "json_extract(data, '$.tokens.cache.write')",
            "json_extract(data, '$.cost')",
            "json_extract(data, '$.modelID')",
            "json_extract(data, '$.providerID')"
        ]
        if let sessionColumn {
            columns.append(sessionColumn)
        }

        let sql: String
        if let sinceRowID = incrementalSinceRowID, sinceRowID > 0 {
            let safeRowID = max(sinceRowID - 64, 0)
            sql = "SELECT \(columns.joined(separator: ", ")) FROM \(table) WHERE rowid >= \(safeRowID) AND time_created >= \(cutoffMilliseconds) AND instr(data, '\"tokens\"') > 0 ORDER BY rowid DESC"
        } else if let sinceTimeMs = incrementalSinceTimeMs, sinceTimeMs > 0 {
            let safeSinceMs = max(cutoffMilliseconds, sinceTimeMs - 10_000)
            sql = "SELECT \(columns.joined(separator: ", ")) FROM \(table) WHERE time_created >= \(safeSinceMs) AND instr(data, '\"tokens\"') > 0 ORDER BY time_created DESC"
        } else {
            sql = "SELECT \(columns.joined(separator: ", ")) FROM \(table) WHERE time_created >= \(cutoffMilliseconds) AND instr(data, '\"tokens\"') > 0 ORDER BY time_created DESC"
        }

        let rows = TokenPilotSQLite.query(
            databasePath: url.path,
            sql: sql,
            maxRows: Self.maxRetainedMessageRows,
            columnCount: columns.count
        )

        var maxTimeMs: Int64 = incrementalSinceTimeMs ?? 0
        var maxRowID: Int64 = incrementalSinceRowID ?? 0
        var collected: [(rawID: String, event: UsageEvent)] = []
        collected.reserveCapacity(rows.count)

        for row in rows {
            guard row.count >= 11,
                  let rawID = row[1],
                  let timeMsDouble = openCodeDouble(row[2]),
                  let timestamp = Self.date(fromMilliseconds: row[2]) else { continue }

            let rowID = row[0].flatMap { Int64($0) } ?? 0
            if rowID > maxRowID { maxRowID = rowID }
            let timeMs = Int64(timeMsDouble)
            if timeMs > maxTimeMs { maxTimeMs = timeMs }

            let input = openCodeInt(row[3])
            let output = openCodeInt(row[4])
            let reasoning = openCodeInt(row[5])
            let cacheRead = openCodeInt(row[6])
            let cacheWrite = openCodeInt(row[7])
            guard input + output + reasoning + cacheRead + cacheWrite > 0 else { continue }

            let cost = openCodeDecimal(row[8])
            let modelID = row[9]
            let providerID = row[10]
            let model = [providerID, modelID].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: "/")

            let sessionID = row.count > 11 ? row[11] : nil
            let label = sessionID.flatMap { sessionLabels[$0] }

            var event = UsageEvent(
                provider: .opencode,
                model: model.isEmpty ? nil : model,
                timestamp: timestamp,
                inputTokens: input,
                outputTokens: output,
                cacheReadTokens: cacheRead,
                cacheCreationTokens: cacheWrite,
                reasoningTokens: reasoning,
                requestCount: 1,
                estimatedCostUSD: (cost ?? 0) > 0 ? cost : nil,
                source: "opencode-session",
                dataSource: .localLog,
                projectLabel: label
            )
            event.sourceEventID = "opencode:\(rawID)"
            collected.append((rawID: rawID, event: event))
        }

        return MessageQueryResult(events: collected, maxTimeCreatedMs: maxTimeMs, maxRowID: maxRowID)
    }

    /// Safety valve for absurdly large stores. The 44-day window keeps the realistic count far
    /// below this, and the newest rows are read first, so this never silently drops recent data.
    private static let maxRetainedMessageRows = 250_000

    private static func retentionCutoffMilliseconds(now: Date) -> Int64 {
        let start = Calendar.current.date(byAdding: .day, value: -44, to: Calendar.current.startOfDay(for: now)) ?? now
        return Int64(start.timeIntervalSince1970 * 1000)
    }

    /// Column that links a message row to a `session` row, across opencode schema generations.
    private static func sessionColumnName(databasePath: String, table: String) -> String? {
        let rows = TokenPilotSQLite.query(
            databasePath: databasePath,
            sql: "PRAGMA table_info(\(table))",
            maxRows: 64,
            columnCount: 6
        )
        let names = rows.compactMap { $0.count > 1 ? $0[1] : nil }
        return names.first { $0 == "session_id" } ?? names.first { $0 == "sessionID" }
    }

    /// Maps session id → workspace folder name from the `session` and `session_v2` tables. Returns
    /// only the last path component so a full workspace path never leaves the adapter.
    private static func sessionLabels(databasePath: String) -> [String: String] {
        var labels: [String: String] = [:]
        for sessionTable in ["session", "session_v2"] {
            guard TokenPilotSQLite.tableExists(databasePath: databasePath, table: sessionTable) else { continue }

            let columns = TokenPilotSQLite.query(
                databasePath: databasePath,
                sql: "PRAGMA table_info(\(sessionTable))",
                maxRows: 64,
                columnCount: 6
            ).compactMap { $0.count > 1 ? $0[1] : nil }
            guard let directoryColumn = columns.first(where: { $0 == "directory" })
                ?? columns.first(where: { $0 == "dir" })
                ?? columns.first(where: { $0 == "path" }) else {
                continue
            }

            let rows = TokenPilotSQLite.query(
                databasePath: databasePath,
                sql: "SELECT id, \(directoryColumn) FROM \(sessionTable) ORDER BY rowid DESC",
                maxRows: 10_000,
                columnCount: 2
            )

            for row in rows {
                guard let id = row.first ?? nil, let directory = row.count > 1 ? row[1] : nil else { continue }
                let trimmed = directory.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                let name = URL(fileURLWithPath: trimmed).lastPathComponent
                guard !name.isEmpty, name != "/" else { continue }
                if labels[id] == nil {
                    labels[id] = name
                }
            }
        }
        return labels
    }

    // MARK: - Legacy JSON sources

    private func readLegacyEvents(roots: [URL]) -> [UsageEvent] {
        let files = openCodeCandidateFiles(in: roots, maxFiles: maxMessages)
        // Legacy files are one message per path, so the file path is the exact dedupe identity;
        // a content-based pass could merge distinct parallel messages, so none is applied here.
        var seenFiles = Set<String>()
        return files.compactMap { file in
            guard seenFiles.insert(file.path).inserted,
                  let text = try? String(contentsOf: file, encoding: .utf8) else { return nil }
            return Self.parseMessage(json: text, fallbackTimestamp: fileModificationDateForOpenCode(file))
        }
    }

    // MARK: - Parsing

    public static func parseMessage(json: String, fallbackTimestamp: Date?, sessionLabel: String? = nil) -> UsageEvent? {
        guard let data = json.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        guard let tokens = root["tokens"] as? [String: Any] else { return nil }

        let input = openCodeInt(tokens["input"])
        let output = openCodeInt(tokens["output"])
        let reasoning = openCodeInt(tokens["reasoning"])
        let cache = tokens["cache"] as? [String: Any]
        let cacheRead = openCodeInt(cache?["read"])
        let cacheWrite = openCodeInt(cache?["write"])
        guard input + output + reasoning + cacheRead + cacheWrite > 0 else { return nil }

        let timestamp = timestampFromOpenCodeTime(root["time"]) ?? fallbackTimestamp
        guard let timestamp else { return nil }

        let cost = openCodeDecimal(root["cost"])
        let modelID = root["modelID"] as? String
        let providerID = root["providerID"] as? String
        let model = [providerID, modelID].compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: "/")

        return UsageEvent(
            provider: .opencode,
            model: model.isEmpty ? nil : model,
            timestamp: timestamp,
            inputTokens: input,
            outputTokens: output,
            cacheReadTokens: cacheRead,
            cacheCreationTokens: cacheWrite,
            reasoningTokens: reasoning,
            requestCount: 1,
            estimatedCostUSD: (cost ?? 0) > 0 ? cost : nil,
            source: "opencode-session",
            dataSource: .localLog,
            isEstimated: false,
            isExperimental: false,
            projectLabel: sessionLabel
        )
    }

    private static func timestampFromOpenCodeTime(_ value: Any?) -> Date? {
        guard let time = value as? [String: Any] else { return nil }
        for key in ["completed", "created"] {
            if let date = date(fromMilliseconds: time[key]) { return date }
        }
        return nil
    }

    private static func date(fromMilliseconds value: Any?) -> Date? {
        guard let milliseconds = openCodeDouble(value), milliseconds > 0 else { return nil }
        return Date(epoch: milliseconds / 1_000)
    }


    // MARK: - Default locations

    static func defaultDatabaseURLs() -> [URL] {
        openCodeDataRoots().flatMap { root in
            ["opencode.db", "opencode-next.db"].map { root.appendingPathComponent($0) }
        }
    }

    static func defaultLegacyMessageRoots() -> [URL] {
        openCodeDataRoots().map { $0.appendingPathComponent("storage/message", isDirectory: true) }
    }

    private static func openCodeDataRoots() -> [URL] {
        var roots: [URL] = []
        let environment = ProcessInfo.processInfo.environment
        if let xdgData = environment["XDG_DATA_HOME"], !xdgData.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            roots.append(URL(fileURLWithPath: (xdgData as NSString).expandingTildeInPath).appendingPathComponent("opencode", isDirectory: true))
        }
        roots.append(FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/share/opencode", isDirectory: true))
        return roots
    }
}

// MARK: - Local helpers

private func openCodeInt(_ value: Any?) -> Int {
    if let int = value as? Int { return max(int.bounded, 0) }
    if let number = value as? NSNumber { return max(number.intValue.bounded, 0) }
    if let string = value as? String, let parsed = Int(string) { return max(parsed.bounded, 0) }
    return 0
}

private func openCodeDouble(_ value: Any?) -> Double? {
    if let double = value as? Double { return double }
    if let number = value as? NSNumber { return number.doubleValue }
    if let string = value as? String { return Double(string) }
    return nil
}

private func openCodeDecimal(_ value: Any?) -> Decimal? {
    if let decimal = value as? Decimal { return decimal }
    if let number = value as? NSNumber { return number.decimalValue }
    if let string = value as? String { return Decimal(string: string, locale: Locale(identifier: "en_US_POSIX")) }
    return nil
}

private func fileModificationDateForOpenCode(_ url: URL) -> Date? {
    (try? FileManager.default.attributesOfItem(atPath: url.path)[.modificationDate] as? Date) ?? nil
}

private func isForbiddenOpenCodePath(_ url: URL) -> Bool {
    let lower = url.lastPathComponent.lowercased()
    return ["auth", "credential", "token", "secret", "cookie", "keychain"].contains { lower.contains($0) }
}

private func openCodeCandidateFiles(in roots: [URL], maxFiles: Int) -> [URL] {
    var files: [URL] = []
    for root in roots {
        guard FileManager.default.fileExists(atPath: root.path) else { continue }
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { continue }
        for case let file as URL in enumerator {
            guard files.count < maxFiles * 4 else { break }
            guard file.pathExtension.lowercased() == "json", !isForbiddenOpenCodePath(file) else { continue }
            files.append(file)
        }
    }
    return files
        .sorted { (fileModificationDateForOpenCode($0) ?? .distantPast) > (fileModificationDateForOpenCode($1) ?? .distantPast) }
        .prefix(maxFiles)
        .map { $0 }
}

extension OpenCodeSessionAdapter: ProviderRefreshAdapter {
    public func refresh(settings: AppSettings, now: Date) async -> ProviderRefreshResult {
        let collected = await collectSnapshotWithErrors(settings: settings, now: now)
        let observedAt = collected.snapshot.updatedAt
        return ProviderRefreshResult(
            snapshot: collected.snapshot,
            capacityObservations: CapacityObservationFactory.observations(from: collected.snapshot, settings: settings, observedAt: observedAt),
            typedErrors: CapacityObservationFactory.errors(from: collected.snapshot, provider: .opencode) + collected.typedErrors,
            observedAt: observedAt
        )
    }
}

private struct OpenCodeFileSignature: Equatable {
    var inode: UInt64
    var dbSize: UInt64
    var dbModDate: Date?
    var walSize: UInt64
    var walModDate: Date?

    static func capture(databaseURL: URL, fileManager: FileManager = .default) -> OpenCodeFileSignature {
        let dbAttrs = (try? fileManager.attributesOfItem(atPath: databaseURL.path)) ?? [:]
        let walAttrs = (try? fileManager.attributesOfItem(atPath: databaseURL.path + "-wal")) ?? [:]
        return OpenCodeFileSignature(
            inode: (dbAttrs[.systemFileNumber] as? NSNumber)?.uint64Value ?? 0,
            dbSize: (dbAttrs[.size] as? NSNumber)?.uint64Value ?? 0,
            dbModDate: dbAttrs[.modificationDate] as? Date,
            walSize: (walAttrs[.size] as? NSNumber)?.uint64Value ?? 0,
            walModDate: walAttrs[.modificationDate] as? Date
        )
    }
}

private final class OpenCodeDatabaseCache: @unchecked Sendable {
    static let shared = OpenCodeDatabaseCache()

    struct Entry {
        var signature: OpenCodeFileSignature
        var table: String
        var sessionColumn: String?
        var lastTimeCreatedMs: Int64
        var lastRowID: Int64
        var eventsByID: [String: UsageEvent]
    }

    private let lock = OSAllocatedUnfairLock()
    private var entries: [String: Entry] = [:]

    func entry(for databaseURL: URL) -> Entry? {
        let key = databaseURL.standardizedFileURL.path
        return lock.withLock { entries[key] }
    }

    func store(_ entry: Entry, for databaseURL: URL) {
        let key = databaseURL.standardizedFileURL.path
        lock.withLock { entries[key] = entry }
    }
}
