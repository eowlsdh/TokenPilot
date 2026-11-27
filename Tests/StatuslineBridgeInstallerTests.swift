import XCTest
@testable import TokenCore

final class StatuslineBridgeInstallerTests: XCTestCase {
    private func makeSandboxDirs() throws -> (home: URL, support: URL, cleanup: () -> Void) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("tokenpilot-bridge-\(UUID().uuidString)", isDirectory: true)
        let home = root.appendingPathComponent("home", isDirectory: true)
        let support = root.appendingPathComponent("support", isDirectory: true)
        try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
        return (home, support, { try? FileManager.default.removeItem(at: root) })
    }

    func testFreshClaudeInstallCreatesExecutableScriptsAndVerifiesSyntax() throws {
        let dirs = try makeSandboxDirs()
        defer { dirs.cleanup() }

        let installer = StatuslineBridgeInstaller(
            homeDirectory: dirs.home,
            appSupportDirectory: dirs.support,
            isSandboxed: false
        )

        XCTAssertEqual(installer.status(for: .claude), .notInstalled)

        let result = try installer.install(target: .claude)
        XCTAssertEqual(result.status, .installed)
        XCTAssertFalse(result.backupCreated)
        XCTAssertFalse(result.chainedExistingCommand)
        XCTAssertTrue(result.syntaxVerified)
        XCTAssertEqual(installer.status(for: .claude), .installed)

        // Idempotent reinstall keeps status == .installed.
        let second = try installer.install(target: .claude)
        XCTAssertEqual(second.status, .installed)
        XCTAssertEqual(installer.status(for: .claude), .installed)
    }

    func testChainsExistingClaudeCommandCreatesBackupAndPreservesOnReinstall() throws {
        let dirs = try makeSandboxDirs()
        defer { dirs.cleanup() }

        let installer = StatuslineBridgeInstaller(
            homeDirectory: dirs.home,
            appSupportDirectory: dirs.support,
            isSandboxed: false
        )

        let settingsURL = installer.settingsURL(for: .claude)
        try FileManager.default.createDirectory(at: settingsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let initialJSON = """
        {
          "theme": "dark",
          "statusLine": {
            "type": "command",
            "command": "echo 'custom prompt'"
          }
        }
        """
        try Data(initialJSON.utf8).write(to: settingsURL)

        let first = try installer.install(target: .claude)
        XCTAssertEqual(first.status, .installedChained)
        XCTAssertTrue(first.backupCreated)
        XCTAssertTrue(first.chainedExistingCommand)
        XCTAssertTrue(FileManager.default.fileExists(atPath: installer.backupURL(for: .claude).path))
        XCTAssertEqual(installer.status(for: .claude), .installedChained)

        // Unrelated settings keys must survive intact.
        let updatedData = try Data(contentsOf: settingsURL)
        let updatedObj = try XCTUnwrap(try JSONSerialization.jsonObject(with: updatedData) as? [String: Any])
        XCTAssertEqual(updatedObj["theme"] as? String, "dark")

        // Reinstall must keep the chained previous command even though settings.json now points to wrapper.
        let second = try installer.install(target: .claude)
        XCTAssertEqual(second.status, .installedChained)
        XCTAssertFalse(second.backupCreated)
        XCTAssertTrue(second.chainedExistingCommand)
    }

    func testAntigravityInstallAndChainingWorks() throws {
        let dirs = try makeSandboxDirs()
        defer { dirs.cleanup() }

        let installer = StatuslineBridgeInstaller(
            homeDirectory: dirs.home,
            appSupportDirectory: dirs.support,
            isSandboxed: false
        )

        let result = try installer.install(target: .antigravity)
        XCTAssertEqual(result.status, .installed)
        XCTAssertEqual(installer.status(for: .antigravity), .installed)
    }

    func testMalformedExistingSettingsThrowsAndLeavesFileUntouched() throws {
        let dirs = try makeSandboxDirs()
        defer { dirs.cleanup() }

        let installer = StatuslineBridgeInstaller(
            homeDirectory: dirs.home,
            appSupportDirectory: dirs.support,
            isSandboxed: false
        )

        let settingsURL = installer.settingsURL(for: .claude)
        try FileManager.default.createDirectory(at: settingsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let malformed = "{ invalid json"
        try Data(malformed.utf8).write(to: settingsURL)

        XCTAssertThrowsError(try installer.install(target: .claude)) { error in
            XCTAssertEqual(error as? StatuslineBridgeError, .invalidExistingSettingsJSON)
        }
        XCTAssertEqual(try String(contentsOf: settingsURL, encoding: .utf8), malformed)
    }

    func testSandboxModeBlocksInstallAndReportsRestrictedStatus() throws {
        let dirs = try makeSandboxDirs()
        defer { dirs.cleanup() }

        let installer = StatuslineBridgeInstaller(
            homeDirectory: dirs.home,
            appSupportDirectory: dirs.support,
            isSandboxed: true
        )

        XCTAssertEqual(installer.status(for: .claude), .sandboxRestricted)
        XCTAssertThrowsError(try installer.install(target: .claude)) { error in
            XCTAssertEqual(error as? StatuslineBridgeError, .sandboxRestricted)
        }
    }

    func testInstalledClaudeWriterRedactsSensitiveFieldsAndForwardsPreviousOutput() throws {
        let dirs = try makeSandboxDirs()
        defer { dirs.cleanup() }

        let installer = StatuslineBridgeInstaller(
            homeDirectory: dirs.home,
            appSupportDirectory: dirs.support,
            isSandboxed: false
        )

        let settingsURL = installer.settingsURL(for: .claude)
        try FileManager.default.createDirectory(at: settingsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let existingJSON = """
        {"statusLine":{"type":"command","command":"printf 'PREV-LINE\\n'"}}
        """
        try Data(existingJSON.utf8).write(to: settingsURL)
        _ = try installer.install(target: .claude)

        let outputFile = dirs.support.appendingPathComponent("custom-out.json")
        let payload = """
        {
          "session_id": "secret-session-123",
          "transcript_path": "/Users/alice/secret/chat.jsonl",
          "cwd": "/Users/alice/private-repo",
          "prompt": "do not capture this",
          "model": {"id": "claude-opus-4-1", "display_name": "Claude Opus 4.1"},
          "context_window": {
            "used_percentage": 42.5,
            "current_usage": {
              "input_tokens": 1200,
              "output_tokens": 300,
              "cache_creation_input_tokens": 100,
              "cache_read_input_tokens": 400
            }
          },
          "rate_limits": {
            "five_hour": {"used_percentage": 37.0, "resets_at": "2026-11-27T18:00:00Z"}
          }
        }
        """

        let process = Process()
        process.executableURL = installer.commandURL(for: .claude)
        var env = ProcessInfo.processInfo.environment
        env["TOKENPILOT_STATUSLINE_OUTPUT"] = outputFile.path
        process.environment = env

        let stdinPipe = Pipe()
        let stdoutPipe = Pipe()
        process.standardInput = stdinPipe
        process.standardOutput = stdoutPipe
        try process.run()
        stdinPipe.fileHandleForWriting.write(Data(payload.utf8))
        stdinPipe.fileHandleForWriting.closeFile()
        process.waitUntilExit()

        XCTAssertEqual(process.terminationStatus, 0)
        let stdout = String(data: stdoutPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)
        XCTAssertEqual(stdout, "PREV-LINE\n")

        let writtenText = try String(contentsOf: outputFile, encoding: .utf8)
        XCTAssertFalse(writtenText.contains("session_id"))
        XCTAssertFalse(writtenText.contains("transcript_path"))
        XCTAssertFalse(writtenText.contains("cwd"))
        XCTAssertFalse(writtenText.contains("private-repo"))
        XCTAssertFalse(writtenText.contains("do not capture"))
        XCTAssertTrue(writtenText.contains("\"used_percentage\":37.0"))
        XCTAssertTrue(writtenText.contains("\"input_tokens\":1200"))
    }
}
