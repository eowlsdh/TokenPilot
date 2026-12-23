import XCTest
import SQLite3
@testable import TokenCore

final class IngestionEngineV2Tests: XCTestCase {
    func testClaudeAdapterFusesStatuslineQuotaWithLocalJSONLHistory() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("fusion-claude-\(UUID().uuidString)", isDirectory: true)
        let projects = directory.appendingPathComponent("projects/workspace-a", isDirectory: true)
        try FileManager.default.createDirectory(at: projects, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let now = Date()
        let iso = ISO8601DateFormatter()
        let statuslineURL = directory.appendingPathComponent("claude-statusline.json")
        let futureReset = iso.string(from: now.addingTimeInterval(3_600))
        let statusPayload = """
        {
          "model": {"display_name": "Claude Sonnet 4"},
          "rate_limits": {
            "five_hour": {"used_percentage": 42, "resets_at": "\(futureReset)"},
            "seven_day": {"used_percentage": 19, "resets_at": "\(iso.string(from: now.addingTimeInterval(86_400)))"}
          },
          "context_window": {
            "used_percentage": 28,
            "current_usage": {"input_tokens": 500, "output_tokens": 100}
          }
        }
        """
        try Data(statusPayload.utf8).write(to: statuslineURL)

        let msg1Time = iso.string(from: now.addingTimeInterval(-1_200))
        let msg2Time = iso.string(from: now.addingTimeInterval(-300))
        let jsonl = """
        {"timestamp":"\(msg1Time)","message":{"id":"msg_1","model":"claude-sonnet-4","usage":{"input_tokens":1000,"output_tokens":200}}}
        {"timestamp":"\(msg2Time)","message":{"id":"msg_2","model":"claude-sonnet-4","usage":{"input_tokens":2500,"output_tokens":300}}}
        """
        try Data(jsonl.utf8).write(to: projects.appendingPathComponent("session.jsonl"))

        var settings = AppSettings(showMockDataWhenDisconnected: false)
        settings.claudeStatusFilePath = statuslineURL.path
        let adapter = ClaudeStatuslineAdapter(fileURL: statuslineURL, fallbackProjectRoots: [projects])
        let snapshot = await adapter.snapshot(settings: settings)

        XCTAssertEqual(snapshot.dataSource, .officialStatusline)
        XCTAssertEqual(snapshot.fiveHour?.usedPercent, 42)
        XCTAssertEqual(snapshot.weekly?.usedPercent, 19)
        XCTAssertEqual(snapshot.contextWindowUsedPercent, 28)
        XCTAssertEqual(snapshot.todayTokens, 4_000)
        XCTAssertEqual(snapshot.events.count, 2)
        XCTAssertEqual(snapshot.statusMessage, "Connected")
    }

    func testCodexFusionFallsBackToLocalSessionWhenWebConnectorFails() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("fusion-codex-fallback-\(UUID().uuidString)", isDirectory: true)
        let sessions = directory.appendingPathComponent("sessions", isDirectory: true)
        try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let now = Date()
        let iso = ISO8601DateFormatter()
        let reset = iso.string(from: now.addingTimeInterval(3_600))
        let row = """
        {"type":"event_msg","timestamp":"\(iso.string(from: now))","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":1200,"output_tokens":300,"total_tokens":1500},"model":"gpt-5.4-codex","rate_limits":{"primary":{"used_percent":31,"resets_at":"\(reset)","window_minutes":300}}}}}
        """
        try Data(row.utf8).write(to: sessions.appendingPathComponent("rollout.jsonl"))

        struct FailingAppServer: CodexAppServerRateLimitClient {
            func readRateLimits() async throws -> Data {
                throw CodexAppServerRateLimitError.timeout
            }
        }

        var settings = AppSettings(showMockDataWhenDisconnected: false)
        settings.codexManual.webConnectorEnabled = true
        let webAdapter = CodexWebUsageAdapter(appServerClient: FailingAppServer(), allowLegacyDirectHTTP: false)
        let adapter = CodexLocalSessionAdapter(sessionRoots: [sessions], webUsageAdapter: webAdapter)

        let result = await adapter.refresh(settings: settings, now: now)
        XCTAssertEqual(result.snapshot.dataSource, .localLog)
        XCTAssertEqual(result.snapshot.todayTokens, 1_500)
        XCTAssertEqual(result.snapshot.fiveHour?.usedPercent, 31)
        XCTAssertEqual(result.snapshot.events.count, 1)
    }

    func testCodexIncrementalReaderHandlesOverEightFilesAndAppendedTotalDeltas() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("codex-inc-\(UUID().uuidString)", isDirectory: true)
        let sessions = directory.appendingPathComponent("sessions", isDirectory: true)
        try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let now = Date()
        let iso = ISO8601DateFormatter()
        let stamp = iso.string(from: now)

        // Create 15 session files (well above the old 8-file cap).
        for index in 0..<15 {
            let line = """
            {"id":"evt-\(index)","type":"event_msg","timestamp":"\(stamp)","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":80,"output_tokens":20,"total_tokens":100},"model":"gpt-5.4-codex"}}}
            """
            try Data(line.utf8).write(to: sessions.appendingPathComponent("rollout-\(index).jsonl"))
        }

        // Add one file using cumulative `total_token_usage` and append to it between refreshes.
        let incrementalFile = sessions.appendingPathComponent("rollout-inc.jsonl")
        let initialLine = """
        {"type":"event_msg","timestamp":"\(stamp)","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":100,"output_tokens":20,"total_tokens":120}}}}
        """
        try Data((initialLine + "\n").utf8).write(to: incrementalFile)

        let adapter = CodexLocalSessionAdapter(sessionRoots: [sessions])
        let settings = AppSettings(showMockDataWhenDisconnected: false)
        let first = await adapter.snapshot(settings: settings, now: now)
        XCTAssertEqual(first.todayTokens, 1_500)
        XCTAssertEqual(first.events.count, 15)

        let appendedLine = """
        {"type":"event_msg","timestamp":"\(stamp)","payload":{"type":"token_count","info":{"total_token_usage":{"input_tokens":190,"output_tokens":50,"total_tokens":240}}}}
        """
        let handle = try FileHandle(forWritingTo: incrementalFile)
        try handle.seekToEnd()
        handle.write(Data((appendedLine + "\n").utf8))
        try handle.close()

        let second = await adapter.snapshot(settings: settings, now: now)
        XCTAssertEqual(second.todayTokens, 1_620)
        XCTAssertEqual(second.events.count, 16)
    }

    func testCodexAdapterRetainsMultiDayEventsWhileCountingTodayOnly() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("codex-multiday-\(UUID().uuidString)", isDirectory: true)
        let sessions = directory.appendingPathComponent("sessions", isDirectory: true)
        try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let now = Date()
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: now) ?? now.addingTimeInterval(-86_400)
        let iso = ISO8601DateFormatter()
        let yRow = """
        {"id":"y-1","type":"event_msg","timestamp":"\(iso.string(from: yesterday))","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":500,"output_tokens":100,"total_tokens":600}}}}
        """
        let tRow = """
        {"id":"t-1","type":"event_msg","timestamp":"\(iso.string(from: now))","payload":{"type":"token_count","info":{"last_token_usage":{"input_tokens":150,"output_tokens":50,"total_tokens":200}}}}
        """
        try Data([yRow, tRow].joined(separator: "\n").utf8).write(to: sessions.appendingPathComponent("rollout.jsonl"))

        let snapshot = await CodexLocalSessionAdapter(sessionRoots: [sessions]).snapshot(settings: AppSettings(showMockDataWhenDisconnected: false), now: now)
        XCTAssertEqual(snapshot.events.count, 2)
        XCTAssertEqual(snapshot.todayTokens, 200)
    }

    func testOpenCodeIncrementalCacheReadsInitialAndAppendedRows() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("opencode-inc-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let dbURL = directory.appendingPathComponent("opencode.db")
        try createOpenCodeFixtureDB(at: dbURL)

        let nowMs = Int64(Date().timeIntervalSince1970 * 1_000)
        try insertOpenCodeRow(
            at: dbURL,
            id: "msg_1",
            sessionID: "sess_1",
            timeCreatedMs: nowMs - 2_000,
            input: 100,
            output: 25,
            cost: 0.05
        )

        var settings = AppSettings(showMockDataWhenDisconnected: false)
        _ = settings.setProviderEnabled(.opencode, isEnabled: true)
        let adapter = OpenCodeSessionAdapter(databaseURLs: [dbURL], legacyMessageRoots: [])

        let first = await adapter.snapshot(settings: settings)
        XCTAssertEqual(first.todayTokens, 125)
        XCTAssertEqual(first.events.count, 1)

        // Unchanged signature returns identical result via fast cache.
        let cached = await adapter.snapshot(settings: settings)
        XCTAssertEqual(cached.todayTokens, 125)
        XCTAssertEqual(cached.events.count, 1)

        // Append new message row and ensure incremental update captures it without losing msg_1.
        try insertOpenCodeRow(
            at: dbURL,
            id: "msg_2",
            sessionID: "sess_1",
            timeCreatedMs: nowMs,
            input: 300,
            output: 75,
            cost: 0.10
        )

        let updated = await adapter.snapshot(settings: settings)
        XCTAssertEqual(updated.todayTokens, 500)
        XCTAssertEqual(updated.events.count, 2)
    }

    func testClaudeOAuthUsageParserSupportsFractionalAndStandardISO8601() throws {
        let payload = """
        {
          "five_hour": {"utilization": 38, "resets_at": "2026-11-27T18:30:00.123Z"},
          "seven_day": {"utilization": 64, "resets_at": "2026-12-02T00:00:00Z"}
        }
        """
        let reading = try XCTUnwrap(ClaudeOAuthUsageParser().parse(Data(payload.utf8)))
        XCTAssertEqual(reading.fiveHourUsedPercent, 38)
        XCTAssertEqual(reading.sevenDayUsedPercent, 64)
        XCTAssertNotNil(reading.fiveHourResetAt)
        XCTAssertNotNil(reading.sevenDayResetAt)
    }

    func testCLIExecutableResolverFindsNvmAndBunExecutablesWithoutSystemPath() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent("resolver-\(UUID().uuidString)", isDirectory: true)
        let nvmBin = home.appendingPathComponent(".nvm/versions/node/v22.12.0/bin", isDirectory: true)
        let bunBin = home.appendingPathComponent(".bun/bin", isDirectory: true)
        try FileManager.default.createDirectory(at: nvmBin, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: bunBin, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: home) }

        let codexExec = nvmBin.appendingPathComponent("codex-test-cli")
        try Data("#!/bin/sh\nexit 0\n".utf8).write(to: codexExec)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: codexExec.path)

        let bunExec = bunBin.appendingPathComponent("bun-test-cli")
        try Data("#!/bin/sh\nexit 0\n".utf8).write(to: bunExec)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bunExec.path)

        let env = ["HOME": home.path, "PATH": ""]
        let resolvedNvm = CLIExecutableResolver.resolve(command: "codex-test-cli", environment: env, homeDirectory: home)
        let resolvedBun = CLIExecutableResolver.resolve(command: "bun-test-cli", environment: env, homeDirectory: home)
        XCTAssertEqual(resolvedNvm?.path, codexExec.standardizedFileURL.path)
        XCTAssertEqual(resolvedBun?.path, bunExec.standardizedFileURL.path)

        // Reject directory paths
        XCTAssertNil(CLIExecutableResolver.resolve(command: nvmBin.path, environment: env, homeDirectory: home))
    }

    func testProviderSnapshotFreshnessStateDistinguishesLiveIdleValidStaleAndDisconnected() {
        let now = Date()
        let live = ProviderSnapshot(
            provider: .claude,
            updatedAt: now,
            fiveHour: LimitWindow(kind: .fiveHour, usedPercent: 25, resetAt: now.addingTimeInterval(3_600)),
            confidence: .high,
            dataSource: .officialStatusline,
            isStale: false
        )
        XCTAssertEqual(live.freshnessState(now: now), .live)

        let idleValid = ProviderSnapshot(
            provider: .claude,
            updatedAt: now.addingTimeInterval(-1_800),
            fiveHour: LimitWindow(kind: .fiveHour, usedPercent: 25, resetAt: now.addingTimeInterval(3_600)),
            confidence: .medium,
            dataSource: .officialStatusline,
            isStale: true
        )
        XCTAssertEqual(idleValid.freshnessState(now: now), .idleValid)

        let stale = ProviderSnapshot(
            provider: .claude,
            updatedAt: now.addingTimeInterval(-90_000),
            confidence: .medium,
            dataSource: .officialStatusline,
            isStale: true
        )
        XCTAssertEqual(stale.freshnessState(now: now), .stale)

        let disconnected = ProviderSnapshot(provider: .claude, confidence: .low, dataSource: .unknown)
        XCTAssertEqual(disconnected.freshnessState(now: now), .disconnected)
    }

    func testLocalSourceFileWatcherFiresOnDirectoryWriteAndStopsCleanly() throws {
        let watchedDir = FileManager.default.temporaryDirectory.appendingPathComponent("watcher-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: watchedDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: watchedDir) }

        let watcher = LocalSourceFileWatcher(debounceInterval: 0.1, minimumCooldown: 0.05)
        let fired = expectation(description: "file watcher notifies change")
        fired.assertForOverFulfill = false
        watcher.start(directories: [watchedDir]) {
            fired.fulfill()
        }

        // Write after a brief setup beat
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.1) {
            try? Data("{}".utf8).write(to: watchedDir.appendingPathComponent("statusline.json"))
        }

        wait(for: [fired], timeout: 3.0)
        watcher.stop()
    }

    func testLocalSourceFileWatcherDetectsNestedNewlyCreatedSubdirectoryWrite() throws {
        let watchedRoot = FileManager.default.temporaryDirectory.appendingPathComponent("watcher-recursive-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: watchedRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: watchedRoot) }

        let watcher = LocalSourceFileWatcher(debounceInterval: 0.1, minimumCooldown: 0.05)
        let fired = expectation(description: "recursive FSEvents detects nested newly created dir write")
        fired.assertForOverFulfill = false
        watcher.start(directories: [watchedRoot]) {
            fired.fulfill()
        }

        DispatchQueue.global().asyncAfter(deadline: .now() + 0.15) {
            let nested = watchedRoot.appendingPathComponent("2026/11/28", isDirectory: true)
            try? FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
            try? Data("{\"type\":\"token_count\"}\n".utf8).write(to: nested.appendingPathComponent("rollout.jsonl"))
        }

        wait(for: [fired], timeout: 4.0)
        watcher.stop()
    }

    func testCodexAdapterParsesPayloadRateLimitsWhenInfoIsNull() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("codex-null-info-\(UUID().uuidString)", isDirectory: true)
        let sessions = directory.appendingPathComponent("sessions/2026/11/24", isDirectory: true)
        try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let now = Date()
        let iso = ISO8601DateFormatter()
        let reset5h = iso.string(from: now.addingTimeInterval(3_600))
        let reset7d = iso.string(from: now.addingTimeInterval(86_400))
        let row = """
        {"type":"event_msg","timestamp":"\(iso.string(from: now))","payload":{"type":"token_count","info":null,"rate_limits":{"primary":{"used_percent":44,"resets_at":"\(reset5h)","window_minutes":300},"secondary":{"used_percent":18,"resets_at":"\(reset7d)","window_minutes":10080}}}}
        """
        try Data((row + "\n").utf8).write(to: sessions.appendingPathComponent("rollout.jsonl"))

        let snapshot = await CodexLocalSessionAdapter(sessionRoots: [directory.appendingPathComponent("sessions")]).snapshot(
            settings: AppSettings(showMockDataWhenDisconnected: false),
            now: now
        )
        XCTAssertEqual(snapshot.fiveHour?.usedPercent, 44)
        XCTAssertEqual(snapshot.weekly?.usedPercent, 18)
        XCTAssertEqual(snapshot.events.count, 0)
    }

    /// The menu bar read Codex's limit off the snapshot while the popover, which draws only evidence,
    /// had a token count for the same reading.
    func testCodexSessionLogQuotaReachesTheBoardAsABridge() async throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let result = try await refreshCodexSession(now: now, rows: [
            codexRow(at: now, tokens: 25, rateLimits: codexRateLimits(now: now, primaryUsed: 63, secondaryUsed: 41))
        ])

        XCTAssertEqual(result.snapshot.dataSource, .localLog)
        XCTAssertEqual(result.capacityObservations.map(\.seriesID.providerWindowID), ["primary", "secondary"])
        XCTAssertTrue(result.capacityObservations.allSatisfy {
            $0.authority == .providerReported && $0.stability == .compatibilityBridge && $0.consent == .notRequired
        })

        let assessments = result.capacityObservations.map { CapacityAssessmentService().assess($0, now: now) }
        XCTAssertTrue(assessments.allSatisfy { $0.alertEligibility == .ineligible }, "showing the limit must not start alerting on it")

        let board = LedgerBoard.build(
            snapshots: [result.snapshot],
            assessments: assessments,
            presentations: assessments.map { CapacityPresentationMapper().map($0) },
            errors: [],
            enabledProviders: [.codex],
            percentDisplay: .remaining,
            language: .en,
            now: now
        )
        let windows = try XCTUnwrap(board.providers.first).percentWindows
        XCTAssertEqual(Set(windows.map(\.label)), ["5h", "7d"])
        XCTAssertEqual(windows.first { $0.label == "5h" }?.remainingPercent, 37)
        XCTAssertEqual(windows.first { $0.label == "7d" }?.remainingPercent, 59)
        XCTAssertTrue(windows.allSatisfy { $0.source == .bridge })
        XCTAssertEqual(board.binding?.provider, .codex)
    }

    /// Usage written after the last quota row is newer than the quota, and must not make it look current.
    func testCodexQuotaKeepsItsOwnAgeWhenNewerRowsCarryNoQuota() async throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let quotaAt = now.addingTimeInterval(-20 * 60)
        let result = try await refreshCodexSession(now: now, rows: [
            codexRow(at: quotaAt, tokens: 25, rateLimits: codexRateLimits(now: now, primaryUsed: 63, secondaryUsed: 41)),
            codexRow(at: now, tokens: 40, rateLimits: nil)
        ])

        XCTAssertFalse(result.snapshot.isStale, "the session itself is active")
        XCTAssertEqual(result.capacityObservations.count, 2)
        for observation in result.capacityObservations {
            XCTAssertEqual(observation.observedAt, quotaAt)
            XCTAssertEqual(CapacityAssessmentService().assess(observation, now: now).freshness, .stale)
        }

        // The menu bar reads the snapshot, and has to call the same reading old.
        var settings = AppSettings(showMockDataWhenDisconnected: false)
        settings.localization.language = .en
        settings.menuBarDisplayTarget = .codex
        let menuBar = MenuBarStatusService()
        XCTAssertTrue(menuBar.title(snapshots: [result.snapshot], settings: settings, modeLabel: "LIVE", now: now).contains("STALE"))
        XCTAssertFalse(menuBar.title(snapshots: [result.snapshot], settings: settings, modeLabel: "LIVE", now: quotaAt).contains("STALE"))

        // The default layout draws the bare percent for every provider and speaks its age.
        settings.menuBarMetricProviders = [.codex]
        let spoken = try XCTUnwrap(menuBar.providerMetricsSegments(snapshots: [result.snapshot], settings: settings, now: now).first)
        XCTAssertTrue(spoken.accessibilityLabel.contains(TokenPilotLocalizer.localized("Stale", language: .en)), spoken.accessibilityLabel)
    }

    /// The opt-in usage lookup can answer for one window only. The other keeps its old log row, and that
    /// row's age must not reach the value that was just fetched.
    func testAFreshCodexWindowIsNotCalledStaleBecauseTheOtherOneIs() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let old = now.addingTimeInterval(-20 * 60)
        let fetched = LimitWindow(kind: .fiveHour, usedPercent: 30, providerWindowID: "codex-oauth-experimental")
        let logged = LimitWindow(kind: .weekly, usedPercent: 41, providerWindowID: "rate-limit", observedAt: old)
        var settings = AppSettings(showMockDataWhenDisconnected: false)
        settings.localization.language = .en
        settings.menuBarDisplayStyle = .compact
        settings.menuBarDisplayTarget = .codex
        func title(_ fiveHour: LimitWindow?) -> String {
            let snapshot = ProviderSnapshot(provider: .codex, updatedAt: now, fiveHour: fiveHour, weekly: logged, dataSource: .localLog, isExperimental: true)
            return MenuBarStatusService().title(snapshots: [snapshot], settings: settings, modeLabel: "LIVE", now: now)
        }

        XCTAssertTrue(title(fetched).contains("70%"), title(fetched))
        XCTAssertFalse(title(fetched).contains("STALE"), title(fetched))
        XCTAssertTrue(title(nil).contains("STALE"), title(nil))

        // A row with a reset time and no percent draws nothing, so it cannot age today's activity.
        let resetOnly = LimitWindow(kind: .weekly, resetAt: now.addingTimeInterval(3_600), providerWindowID: "rate-limit", observedAt: old)
        let active = ProviderSnapshot(provider: .codex, updatedAt: now, weekly: resetOnly, todayTokens: 400, dataSource: .localLog, isExperimental: true)
        XCTAssertFalse(MenuBarStatusService().title(snapshots: [active], settings: settings, modeLabel: "LIVE", now: now).contains("STALE"))
    }

    /// Token counts alone are activity, and a hand-typed window is not something Codex reported.
    func testCodexActivityWithoutReportedQuotaProducesNoEvidence() async throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let result = try await refreshCodexSession(now: now, rows: [codexRow(at: now, tokens: 25, rateLimits: nil)])
        XCTAssertEqual(result.snapshot.todayTokens, 25)
        XCTAssertTrue(result.capacityObservations.isEmpty)

        let typed = ProviderSnapshot(
            provider: .codex,
            updatedAt: now,
            fiveHour: LimitWindow(kind: .fiveHour, usedPercent: 50),
            weekly: LimitWindow(kind: .weekly, usedPercent: 20, providerWindowID: "codex-oauth-experimental"),
            dataSource: .localLog
        )
        XCTAssertTrue(CapacityObservationFactory.observations(from: typed, settings: AppSettings(), observedAt: now).isEmpty)
    }

    private func refreshCodexSession(now: Date, rows: [String]) async throws -> ProviderRefreshResult {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("rollout.jsonl")
        try Data((rows.joined(separator: "\n") + "\n").utf8).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: now], ofItemAtPath: file.path)
        return await CodexLocalSessionAdapter(sessionRoots: [directory])
            .refresh(settings: AppSettings(showMockDataWhenDisconnected: false), now: now)
    }

    private func codexRow(at timestamp: Date, tokens: Int, rateLimits: String?) -> String {
        let limits = rateLimits.map { ",\"rate_limits\":\($0)" } ?? ""
        return "{\"type\":\"event_msg\",\"timestamp\":\"\(ISO8601DateFormatter().string(from: timestamp))\",\"payload\":{\"type\":\"token_count\",\"info\":{\"last_token_usage\":{\"input_tokens\":\(tokens),\"output_tokens\":0,\"total_tokens\":\(tokens)}}\(limits)}}"
    }

    private func codexRateLimits(now: Date, primaryUsed: Int, secondaryUsed: Int) -> String {
        let iso = ISO8601DateFormatter()
        let fiveHour = iso.string(from: now.addingTimeInterval(3_600))
        let weekly = iso.string(from: now.addingTimeInterval(2 * 86_400))
        return "{\"primary\":{\"used_percent\":\(primaryUsed),\"resets_at\":\"\(fiveHour)\",\"window_minutes\":300},\"secondary\":{\"used_percent\":\(secondaryUsed),\"resets_at\":\"\(weekly)\",\"window_minutes\":10080}}"
    }

    func testIngestionDiagnosticsServiceRedactsAndProvidesHints() {
        var settings = AppSettings(showMockDataWhenDisconnected: false)
        _ = settings.setProviderEnabled(.claude, isEnabled: true)
        let claudeSnapshot = ProviderSnapshot(
            provider: .claude,
            updatedAt: Date(),
            todayTokens: 1_200,
            confidence: .medium,
            dataSource: .localLog,
            isStale: false,
            statusMessage: "Reading /Users/secretuser/.claude/projects"
        )
        let diagnostics = IngestionDiagnosticsService.diagnose(
            snapshots: [claudeSnapshot],
            sources: [],
            settings: settings
        )

        let claude = diagnostics.first { $0.provider == .claude }
        XCTAssertEqual(claude?.freshness, .live)
        XCTAssertEqual(claude?.hasQuotaWindow, false)
        XCTAssertEqual(claude?.todayTokens, 1_200)
        XCTAssertFalse(claude?.summary.contains("secretuser") == true)
        XCTAssertNotNil(claude?.recoveryHint)
    }

    // MARK: - SQLite Fixture Helpers

    private func createOpenCodeFixtureDB(at url: URL) throws {
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &db), SQLITE_OK)
        defer { if let db { sqlite3_close(db) } }
        let ddl = """
        CREATE TABLE session (id TEXT PRIMARY KEY, directory TEXT);
        CREATE TABLE session_message (id TEXT PRIMARY KEY, session_id TEXT, time_created INTEGER, data TEXT);
        INSERT INTO session (id, directory) VALUES ('sess_1', '/tmp/demo-project');
        """
        XCTAssertEqual(sqlite3_exec(db, ddl, nil, nil, nil), SQLITE_OK)
    }

    private func insertOpenCodeRow(
        at url: URL,
        id: String,
        sessionID: String,
        timeCreatedMs: Int64,
        input: Int,
        output: Int,
        cost: Double
    ) throws {
        var db: OpaquePointer?
        XCTAssertEqual(sqlite3_open(url.path, &db), SQLITE_OK)
        defer { if let db { sqlite3_close(db) } }
        let json = """
        {"tokens":{"input":\(input),"output":\(output),"reasoning":0,"cache":{"read":0,"write":0}},"cost":\(cost),"modelID":"claude-sonnet-4","providerID":"anthropic"}
        """
        let sql = "INSERT INTO session_message (id, session_id, time_created, data) VALUES ('\(id)', '\(sessionID)', \(timeCreatedMs), '\(json)');"
        XCTAssertEqual(sqlite3_exec(db, sql, nil, nil, nil), SQLITE_OK)
    }
}
