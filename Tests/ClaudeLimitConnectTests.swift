import XCTest
@testable import TokenCore

final class ClaudeLimitCaptureTests: XCTestCase {
    private var directory = FileManager.default.temporaryDirectory
    private var file: URL { directory.appendingPathComponent("support/claude-statusline.json") }
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("tokenpilot-capture-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    private func payload(five: Double, resetsIn: TimeInterval = 3_600, seven: Double = 10, sevenResetsIn: TimeInterval = 86_400) -> Data {
        let reset = Int(now.timeIntervalSince1970 + resetsIn)
        let week = Int(now.timeIntervalSince1970 + sevenResetsIn)
        return Data(#"{"rate_limits":{"five_hour":{"used_percentage":\#(five),"resets_at":\#(reset)},"seven_day":{"used_percentage":\#(seven),"resets_at":\#(week)}}}"#.utf8)
    }

    private func savedFiveHour() throws -> Double? {
        try XCTUnwrap(ClaudeLimitCapture.reading(from: Data(contentsOf: file))).rateLimits?.fiveHour?.usedPercentage
    }

    private func setAge(_ seconds: TimeInterval) throws {
        try FileManager.default.setAttributes([.modificationDate: now.addingTimeInterval(-seconds)], ofItemAtPath: file.path)
    }

    func testOnlyUsageNumbersAreSaved() throws {
        let input = Data(#"""
        {"session_id":"s-1","transcript_path":"/tmp/someone/.claude/projects/x.jsonl","cwd":"/tmp/someone/Secret",
         "workspace":{"current_dir":"/tmp/someone/Secret"},"version":"9","prompt":"hello",
         "model":{"id":"claude-opus","display_name":"Opus\b\n  5"},
         "context_window":{"used_percentage":12.5,"context_window_size":200000,
          "current_usage":{"input_tokens":10,"output_tokens":20,"cache_creation_input_tokens":30,"cache_read_input_tokens":40}},
         "rate_limits":{"five_hour":{"used_percentage":41.9,"resets_at":1800003600},"seven_day":{"used_percentage":130,"resets_at":1800600000}},
         "cost":{"total_cost_usd":1.25,"total_duration_ms":99}}
        """#.utf8)

        let line = try ClaudeLimitCapture.record(input, to: file, now: now)

        XCTAssertEqual(line, "Opus 5 · 5h 41% used · 7d 100% used")
        let saved = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? NSDictionary)
        XCTAssertEqual(saved, [
            "model": ["display_name": "Opus 5"],
            "context_window": [
                "current_usage": ["input_tokens": 10, "output_tokens": 20, "cache_creation_input_tokens": 30, "cache_read_input_tokens": 40]
            ],
            "rate_limits": [
                "five_hour": ["used_percentage": 41.9, "resets_at": 1_800_003_600],
                "seven_day": ["used_percentage": 100, "resets_at": 1_800_600_000]
            ],
            "cost": ["total_cost_usd": 1.25]
        ] as NSDictionary)
    }

    func testInputThatIsNotAnObjectLeavesTheSavedReadingAlone() throws {
        _ = try ClaudeLimitCapture.record(payload(five: 40), to: file, now: now)
        let before = try Data(contentsOf: file)
        for input in ["", "not json", "[]", "\"text\"", String(repeating: " ", count: ClaudeLimitCapture.maximumInputBytes) + "{}"] {
            XCTAssertNil(try ClaudeLimitCapture.record(Data(input.utf8), to: file, now: now))
        }
        XCTAssertEqual(try Data(contentsOf: file), before)
    }

    /// A new session has no limits until its first response, and must not make the last ones disappear or look new.
    func testAReadingWithoutLimitsKeepsLiveOnesAndTheirAge() throws {
        _ = try ClaudeLimitCapture.record(payload(five: 40), to: file, now: now)
        try setAge(1_000)
        _ = try ClaudeLimitCapture.record(Data("{}".utf8), to: file, now: now)

        XCTAssertEqual(try savedFiveHour(), 40)
        let date = try XCTUnwrap(FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date)
        XCTAssertEqual(date.timeIntervalSince(now), -1_000, accuracy: 1)

        // Nor does a window that ended before this one, however long ago the last reading came.
        _ = try ClaudeLimitCapture.record(payload(five: 90, resetsIn: -100, sevenResetsIn: -100), to: file, now: now)
        XCTAssertEqual(try savedFiveHour(), 40)

        _ = try ClaudeLimitCapture.record(payload(five: 90, resetsIn: -100), to: file, now: now)
        XCTAssertEqual(try savedFiveHour(), 40, "its week is still running, but the reading is from before the reset")

        // Once both windows have reset there is nothing left to keep.
        _ = try ClaudeLimitCapture.record(Data("{}".utf8), to: file, now: now.addingTimeInterval(2 * 86_400))
        XCTAssertNil(try savedFiveHour())
    }

    func testAnIdleSessionDoesNotReplaceANewerReading() throws {
        _ = try ClaudeLimitCapture.record(payload(five: 40), to: file, now: now)
        try setAge(10)
        _ = try ClaudeLimitCapture.record(payload(five: 30), to: file, now: now)
        XCTAssertEqual(try savedFiveHour(), 40, "less used in the same window is an earlier reading")
        _ = try ClaudeLimitCapture.record(payload(five: 90, resetsIn: 1_800), to: file, now: now)
        XCTAssertEqual(try savedFiveHour(), 40, "so is a window that ends before this one")

        _ = try ClaudeLimitCapture.record(payload(five: 41), to: file, now: now)
        XCTAssertEqual(try savedFiveHour(), 41)
        try setAge(10)
        _ = try ClaudeLimitCapture.record(payload(five: 2, resetsIn: 5 * 3_600), to: file, now: now)
        XCTAssertEqual(try savedFiveHour(), 2, "a later window starts low")
        // A plan upgrade lowers the percentage for good.
        try setAge(ClaudeLimitCapture.settlingInterval)
        _ = try ClaudeLimitCapture.record(payload(five: 1, resetsIn: 5 * 3_600), to: file, now: now)
        XCTAssertEqual(try savedFiveHour(), 1)

        // Claude Code can leave out one window. The file then says what the last response said, and no more.
        let only = #"{"rate_limits":{"seven_day":{"used_percentage":11,"resets_at":\#(Int(now.timeIntervalSince1970) + 86_400)}}}"#
        _ = try ClaudeLimitCapture.record(Data(only.utf8), to: file, now: now)
        XCTAssertNil(try savedFiveHour())
    }

    func testReadsWhatTheBridgeScriptWrote() throws {
        let reading = try XCTUnwrap(ClaudeLimitCapture.reading(from: Data(#"""
        {"model":{"id":null,"display_name":null},"context_window":{"used_percentage":null,"current_usage":{"input_tokens":0}},
         "rate_limits":{"five_hour":{"used_percentage":40.0,"resets_at":"1800003600"},"seven_day":{"used_percentage":true}}}
        """#.utf8)))
        XCTAssertEqual(reading.rateLimits, .init(fiveHour: .init(usedPercentage: 40, resetsAt: 1_800_003_600), sevenDay: nil))
    }

    func testForgetRemovesTheReading() throws {
        _ = try ClaudeLimitCapture.record(payload(five: 40), to: file, now: now)
        try ClaudeLimitCapture.forget(file: file)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
        XCTAssertNoThrow(try ClaudeLimitCapture.forget(file: file))
    }

    func testCaptureIsACommand() {
        XCTAssertTrue(TokenPilotCLIService.isCLIInvocation(["capture"]))
        XCTAssertEqual(try? TokenPilotCLIService.parse(arguments: ["capture"]).get(), .capture())
        XCTAssertEqual(try? TokenPilotCLIService.parse(arguments: ["capture", "--forget"]).get(), .capture(forget: true))
        guard case .failure(.unknownCommand("--wat")) = TokenPilotCLIService.parse(arguments: ["capture", "--wat"]) else {
            return XCTFail("an unknown flag must not be taken as a reading")
        }
        XCTAssertTrue(TokenPilotCLIService.helpText.contains("TokenPilot capture [--forget]"))
    }

    // MARK: - What the app makes of it

    private func snapshot(configured: URL, connected: URL) async -> ProviderSnapshot {
        var settings = AppSettings()
        _ = settings.setProviderEnabled(.claude, isEnabled: true)
        settings.claudeStatusFilePath = configured.path
        return await ClaudeStatuslineAdapter(connectedFileURL: connected, fallbackProjectRoots: []).snapshot(settings: settings)
    }

    private func livePayload() -> Data {
        Data(#"{"rate_limits":{"five_hour":{"used_percentage":40,"resets_at":\#(Int(Date().timeIntervalSince1970) + 3_600)}}}"#.utf8)
    }

    func testTheConnectionFollowsTheSavedReading() async throws {
        var current = await snapshot(configured: file, connected: file)
        XCTAssertEqual(ClaudeLimitConnection(snapshot: current), .notConnected)

        _ = try ClaudeLimitCapture.record(Data("{}".utf8), to: file)
        current = await snapshot(configured: file, connected: file)
        XCTAssertEqual(ClaudeLimitConnection(snapshot: current), .waiting)

        _ = try ClaudeLimitCapture.record(livePayload(), to: file)
        current = await snapshot(configured: file, connected: file)
        XCTAssertEqual(ClaudeLimitConnection(snapshot: current), .connected)
        XCTAssertEqual(ClaudeLimitConnection(snapshot: nil), .notConnected)
    }

    /// "Check all" stores the projects folder as Claude's source, and the limits were never read after that.
    func testLimitsAreReadWhenTheSourceIsTheProjectsFolder() async throws {
        let projects = directory.appendingPathComponent("projects")
        try FileManager.default.createDirectory(at: projects, withIntermediateDirectories: true)
        let time = ISO8601DateFormatter().string(from: Date())
        try Data(#"{"timestamp":"\#(time)","message":{"id":"m1","model":"claude-opus","usage":{"input_tokens":700,"output_tokens":7}}}"#.utf8)
            .write(to: projects.appendingPathComponent("a.jsonl"))
        _ = try ClaudeLimitCapture.record(livePayload(), to: file)
        let old = Date().addingTimeInterval(-3_600)
        try FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: file.path)

        let current = await snapshot(configured: projects, connected: file)

        XCTAssertEqual(current.fiveHour?.usedPercent, 40)
        XCTAssertEqual(current.todayTokens, 707)
        // New activity does not make the limit new.
        let observedAt = try XCTUnwrap(current.fiveHour?.observedAt)
        XCTAssertEqual(observedAt.timeIntervalSince(old), 0, accuracy: 1)
        XCTAssertGreaterThan(current.updatedAt, observedAt)
    }
}

/// Runs the exact text the app copies, against a throwaway home and a stand-in for the app.
final class ClaudeLimitCommandTests: XCTestCase {
    private var root = FileManager.default.temporaryDirectory
    private var config: URL { root.appendingPathComponent("home/.claude") }
    private var settings: URL { config.appendingPathComponent("settings.json") }
    /// The last quote carries a combining accent, which makes the two one `Character` that is not a quote.
    private var app: URL {
        root.appendingPathComponent(#"It's \ My\'App"# + String(decoding: [0x27, 0xCC, 0x81], as: UTF8.self) + "/TokenPilot")
    }
    private var captured: URL { root.appendingPathComponent("captured") }

    override func setUpWithError() throws {
        try XCTSkipUnless(FileManager.default.isExecutableFile(atPath: "/usr/bin/jq"), "needs the jq that comes with macOS")
        root = FileManager.default.temporaryDirectory.appendingPathComponent("tokenpilot-connect-\(UUID().uuidString)").resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: config, withIntermediateDirectories: true)
        try writeApp(at: app)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: root)
    }

    /// Answers like the app: a line on stdout, and the input or the request to forget on disk.
    private func writeApp(at url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("#!/bin/sh\nif [ \"$2\" = --forget ]; then rm -f '\(captured.path)'; else cat > '\(captured.path)'; echo app line; fi\n".utf8).write(to: url)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }

    private struct Output {
        let status: Int32
        let text: String
    }

    private func shell(_ command: String, input: String = "") throws -> Output {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-f", "-c", command]
        // Nothing here may reach the real settings, whichever variable the command goes by.
        process.environment = ["HOME": root.appendingPathComponent("home").path, "CLAUDE_CONFIG_DIR": config.path, "PATH": "/usr/bin:/bin"]
        let stdin = Pipe(), stdout = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        process.standardError = stdout
        try process.run()
        try stdin.fileHandleForWriting.write(contentsOf: Data(input.utf8))
        try stdin.fileHandleForWriting.close()
        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return Output(status: process.terminationStatus, text: String(decoding: data, as: UTF8.self))
    }

    @discardableResult
    private func connect(_ executable: URL? = nil) throws -> Output {
        try shell(ClaudeLimitCommand.connect(executable: (executable ?? app).path, language: .en))
    }

    private func disconnect() throws -> Output {
        try shell(ClaudeLimitCommand.disconnect(executable: app.path, language: .en))
    }

    private func savedSettings() throws -> NSDictionary {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: settings)) as? NSDictionary)
    }

    private func statusLine(_ input: String) throws -> String {
        let command = try XCTUnwrap((savedSettings()["statusLine"] as? NSDictionary)?["command"] as? String)
        try? FileManager.default.removeItem(at: captured)
        return try shell(command, input: input).text
    }

    /// The capture runs beside the user's own line, so it may finish a moment later.
    private func waitForCapture() throws -> String {
        for _ in 0..<200 where (try? Data(contentsOf: captured))?.isEmpty != false { usleep(10_000) }
        return try String(contentsOf: captured, encoding: .utf8)
    }

    private func leftovers() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: config.path).filter { $0 != "settings.json" }.sorted()
    }

    func testConnectsWithoutAnySettingsAndPutsThemBack() throws {
        let result = try connect()
        XCTAssertEqual(result.status, 0, result.text)
        XCTAssertEqual(result.text, LedgerL10n.text("connect.done", .en) + "\n")
        XCTAssertEqual(try String(contentsOf: captured, encoding: .utf8), "{}", "the app hears about it at once")

        XCTAssertEqual(try statusLine(#"{"a":1}"#), "app line\n")
        XCTAssertEqual(try waitForCapture(), #"{"a":1}"#)

        XCTAssertEqual(try disconnect().text, LedgerL10n.text("connect.undone", .en) + "\n")
        XCTAssertEqual(try savedSettings(), [:])
        XCTAssertFalse(FileManager.default.fileExists(atPath: captured.path))
        XCTAssertEqual(try leftovers(), [])
    }

    func testKeepsTheUsersStatusLineAndEverythingElse() throws {
        let command = #"in=$(cat); printf '%s|%s' "it's $in" 'a "b" \n $HOME'"#
        let original: NSDictionary = [
            "env": ["KEY": "한글"], "number": 0.1, "big": 9_007_199_254_740_993, "none": NSNull(),
            "statusLine": ["type": "command", "command": command, "padding": 2]
        ]
        try JSONSerialization.data(withJSONObject: original).write(to: settings)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: settings.path)
        let before = try Data(contentsOf: settings)
        let input = #"{"cwd":"/tmp/a b","q":"it's \\n \"x\" $HOME"}"#
        let expected = try shell(command, input: input).text
        XCTAssertTrue(expected.contains("it's"))

        let result = try connect()
        XCTAssertEqual(result.status, 0, result.text)

        XCTAssertEqual(try statusLine(input), expected)
        XCTAssertEqual(try waitForCapture(), input)
        let connected = NSMutableDictionary(dictionary: try savedSettings())
        XCTAssertEqual((connected["statusLine"] as? NSDictionary)?["padding"] as? Int, 2)
        connected["statusLine"] = original["statusLine"]
        XCTAssertEqual(connected, original)
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: settings.path)[.posixPermissions] as? Int, 0o600)
        XCTAssertEqual(try leftovers().count, 1)
        let backup = config.appendingPathComponent(try XCTUnwrap(leftovers().first))
        XCTAssertEqual(try Data(contentsOf: backup), before)
        XCTAssertTrue(result.text.hasSuffix("\n\(LedgerL10n.text("connect.backup", .en))\n\(backup.path)\n"), result.text)
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: backup.path)[.posixPermissions] as? Int, 0o600)

        XCTAssertEqual(try disconnect().status, 0)
        XCTAssertEqual(try savedSettings(), original)
        XCTAssertEqual(try Data(contentsOf: backup), before, "even within the same second")
        XCTAssertEqual(try leftovers().count, 1)
    }

    /// The app moved, or the user was not sure it worked.
    func testConnectingAgainDoesNotNest() throws {
        try Data(#"{"statusLine":{"type":"command","command":"echo mine"}}"#.utf8).write(to: settings)
        try connect()
        let once = try savedSettings()
        try connect()
        XCTAssertEqual(try savedSettings(), once)

        let moved = root.appendingPathComponent("Applications/TokenPilot")
        try writeApp(at: moved)
        try connect(moved)
        let command = try XCTUnwrap((savedSettings()["statusLine"] as? NSDictionary)?["command"] as? String)
        XCTAssertTrue(command.contains(moved.path))
        XCTAssertFalse(command.contains("It's"))
        XCTAssertEqual(try statusLine("{}"), "mine\n")

        XCTAssertEqual(try disconnect().status, 0)
        XCTAssertEqual((try savedSettings()["statusLine"] as? NSDictionary)?["command"] as? String, "echo mine")
    }

    func testTheUsersStatusLineOutlivesTheApp() throws {
        try Data(#"{"statusLine":{"type":"command","command":"echo mine"}}"#.utf8).write(to: settings)
        try connect()
        try FileManager.default.removeItem(at: app)
        XCTAssertEqual(try statusLine("{}"), "mine\n")
        XCTAssertEqual(try disconnect().status, 0)
        XCTAssertEqual((try savedSettings()["statusLine"] as? NSDictionary)?["command"] as? String, "echo mine")
    }

    func testAFailureChangesNothing() throws {
        let failed = LedgerL10n.text("connect.failed", .en) + "\n"
        for broken in [#"{"a":1,}"#, "[]", #"{"statusLine":"text"}"#, ""] {
            try Data(broken.utf8).write(to: settings)
            let result = try connect()
            XCTAssertEqual(result.status, 1, broken)
            XCTAssertEqual(result.text, failed, broken)
            XCTAssertEqual(try String(contentsOf: settings, encoding: .utf8), broken)
            XCTAssertEqual(try leftovers(), [], broken)
            XCTAssertFalse(FileManager.default.fileExists(atPath: captured.path), "the app must not say it is waiting")
        }

        let good = #"{"statusLine":{"type":"command","command":"echo mine"}}"#
        try Data(good.utf8).write(to: settings)
        let missing = try connect(root.appendingPathComponent("nowhere/TokenPilot"))
        XCTAssertEqual(missing.status, 1)
        XCTAssertEqual(missing.text, failed)
        XCTAssertEqual(try String(contentsOf: settings, encoding: .utf8), good)

        try FileManager.default.removeItem(at: settings)
        XCTAssertEqual(try connect(root.appendingPathComponent("nowhere/TokenPilot")).status, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: settings.path), "there were no settings before")

        // A link to dotfiles that are not there yet.
        let target = root.appendingPathComponent("missing.json").path
        try FileManager.default.createSymbolicLink(atPath: settings.path, withDestinationPath: target)
        XCTAssertEqual(try connect().status, 1)
        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: settings.path), target)
        XCTAssertFalse(FileManager.default.fileExists(atPath: target))
        XCTAssertEqual(try leftovers(), [])
    }

    func testDisconnectingAfterTheSettingsWereDeletedForgetsTheReading() throws {
        try connect()
        try FileManager.default.removeItem(at: settings)
        let result = try disconnect()
        XCTAssertEqual(result.status, 0)
        XCTAssertEqual(result.text, LedgerL10n.text("connect.notConnected", .en) + "\n")
        XCTAssertFalse(FileManager.default.fileExists(atPath: captured.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: settings.path))
    }

    /// `read` fails on a line without its line break, and a script that uses it would print nothing.
    func testTheUsersStatusLineGetsItsInputUnchanged() throws {
        let original = #"{"statusLine":{"type":"command","command":"IFS= read -r line && echo \"got $line\" || echo none"}}"#
        try Data(original.utf8).write(to: settings)
        try connect()
        XCTAssertEqual(try statusLine("{}\n"), "got {}\n")
        XCTAssertEqual(try waitForCapture(), "{}\n")
        XCTAssertEqual(try statusLine("{}"), "none\n")
    }

    func testDisconnectingWithoutAConnectionChangesNothing() throws {
        let text = #"{ "statusLine": {"type":"command","command":"echo mine"} }"#
        try Data(text.utf8).write(to: settings)
        let result = try disconnect()
        XCTAssertEqual(result.status, 0)
        XCTAssertEqual(result.text, LedgerL10n.text("connect.notConnected", .en) + "\n")
        XCTAssertEqual(try String(contentsOf: settings, encoding: .utf8), text)
        XCTAssertEqual(try leftovers(), [])
    }

    func testALinkedSettingsFileStaysALink() throws {
        let dotfiles = root.appendingPathComponent("dotfiles")
        try FileManager.default.createDirectory(at: dotfiles, withIntermediateDirectories: true)
        let target = dotfiles.appendingPathComponent("claude.json")
        try Data(#"{"theme":"dark"}"#.utf8).write(to: target)
        try FileManager.default.createSymbolicLink(at: settings, withDestinationURL: target)

        XCTAssertEqual(try connect().status, 0)

        XCTAssertEqual(try FileManager.default.destinationOfSymbolicLink(atPath: settings.path), target.path)
        XCTAssertNotNil(try savedSettings()["statusLine"])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: dotfiles.path), ["claude.json"])
    }

    func testCommandsAreOneLineInEveryLanguage() {
        for language in TokenPilotLanguage.allCases {
            for command in [ClaudeLimitCommand.connect(executable: "/A/T", language: language), ClaudeLimitCommand.disconnect(executable: "/A/T", language: language)] {
                XCTAssertFalse(command.contains { $0.isNewline })
            }
        }
        let translocated = ClaudeLimitCommand.connect(executable: "/private/var/folders/x/AppTranslocation/Y/d/TokenPilot.app/Contents/MacOS/TokenPilot", language: .en)
        XCTAssertFalse(translocated.contains("AppTranslocation"))
        XCTAssertTrue(translocated.contains("'/Applications/TokenPilot.app/Contents/MacOS/TokenPilot'"))
    }
}
