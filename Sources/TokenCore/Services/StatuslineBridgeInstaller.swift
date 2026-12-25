import Foundation

public enum StatuslineBridgeTarget: String, CaseIterable, Identifiable, Sendable {
    case claude
    case antigravity

    public var id: String { rawValue }

    public var provider: Provider {
        switch self {
        case .claude: return .claude
        case .antigravity: return .gemini
        }
    }
}

public enum StatuslineBridgeStatus: Equatable, Sendable {
    case installed
    case installedChained
    case notInstalled
    case sandboxRestricted
}

public struct StatuslineBridgeInstallResult: Equatable, Sendable {
    public let target: StatuslineBridgeTarget
    public let status: StatuslineBridgeStatus
    public let backupCreated: Bool
    public let chainedExistingCommand: Bool
    public let syntaxVerified: Bool

    public init(
        target: StatuslineBridgeTarget,
        status: StatuslineBridgeStatus,
        backupCreated: Bool,
        chainedExistingCommand: Bool,
        syntaxVerified: Bool
    ) {
        self.target = target
        self.status = status
        self.backupCreated = backupCreated
        self.chainedExistingCommand = chainedExistingCommand
        self.syntaxVerified = syntaxVerified
    }
}

public enum StatuslineBridgeError: LocalizedError, Equatable, Sendable {
    case sandboxRestricted
    case invalidExistingSettingsJSON
    case writeFailed(String)
    case verificationFailed(String)

    public var errorDescription: String? {
        switch self {
        case .sandboxRestricted:
            return "1-click bridge installation is unavailable inside the App Store sandbox."
        case .invalidExistingSettingsJSON:
            return "Existing settings.json is not valid JSON. Back it up or fix syntax before installing."
        case .writeFailed(let detail):
            return "Could not write statusline bridge files: \(detail)"
        case .verificationFailed(let detail):
            return "Bridge script syntax check failed: \(detail)"
        }
    }
}

/// Safely installs and verifies local statusline wrapper + metadata writer scripts for
/// Claude Code and Antigravity CLI without touching or capturing sensitive payload fields.
public struct StatuslineBridgeInstaller: Sendable {
    public let homeDirectory: URL
    public let appSupportDirectory: URL
    public let isSandboxed: Bool

    public init(
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        appSupportDirectory: URL? = nil,
        isSandboxed: Bool = StatuslineBridgeInstaller.detectSandboxedEnvironment()
    ) {
        self.homeDirectory = homeDirectory
        self.appSupportDirectory = appSupportDirectory ?? homeDirectory
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Application Support", isDirectory: true)
            .appendingPathComponent("TokenPilot", isDirectory: true)
        self.isSandboxed = isSandboxed
    }

    public static func detectSandboxedEnvironment(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        homePath: String = NSHomeDirectory()
    ) -> Bool {
        if let container = environment["APP_SANDBOX_CONTAINER_ID"],
           !container.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return true
        }
        return homePath.contains("/Library/Containers/")
    }

    public func settingsURL(for target: StatuslineBridgeTarget) -> URL {
        switch target {
        case .claude:
            return homeDirectory
                .appendingPathComponent(".claude", isDirectory: true)
                .appendingPathComponent("settings.json")
        case .antigravity:
            return homeDirectory
                .appendingPathComponent(".gemini", isDirectory: true)
                .appendingPathComponent("antigravity-cli", isDirectory: true)
                .appendingPathComponent("settings.json")
        }
    }

    public func backupURL(for target: StatuslineBridgeTarget) -> URL {
        settingsURL(for: target).appendingPathExtension("tokenpilot-backup")
    }

    public func writerURL(for target: StatuslineBridgeTarget) -> URL {
        switch target {
        case .claude:
            return appSupportDirectory.appendingPathComponent("claude-statusline-writer.py")
        case .antigravity:
            return appSupportDirectory.appendingPathComponent("antigravity-statusline-writer.py")
        }
    }

    public func commandURL(for target: StatuslineBridgeTarget) -> URL {
        switch target {
        case .claude:
            return appSupportDirectory.appendingPathComponent("claude-statusline.sh")
        case .antigravity:
            return appSupportDirectory.appendingPathComponent("antigravity-statusline.sh")
        }
    }

    public func outputURL(for target: StatuslineBridgeTarget) -> URL {
        switch target {
        case .claude:
            return appSupportDirectory.appendingPathComponent("claude-statusline.json")
        case .antigravity:
            return appSupportDirectory.appendingPathComponent("antigravity-statusline.json")
        }
    }

    public func status(for target: StatuslineBridgeTarget) -> StatuslineBridgeStatus {
        guard !isSandboxed else { return .sandboxRestricted }

        let fm = FileManager.default
        let settingsFile = settingsURL(for: target)
        let commandFile = commandURL(for: target)
        let writerFile = writerURL(for: target)

        guard fm.isExecutableFile(atPath: commandFile.path),
              fm.fileExists(atPath: writerFile.path),
              let data = try? boundedFileData(at: settingsFile, maxBytes: 512 * 1024),
              let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let statusLine = root["statusLine"] as? [String: Any],
              (statusLine["type"] as? String) == "command",
              let configuredCommand = statusLine["command"] as? String,
              configuredCommand.trimmingCharacters(in: .whitespacesAndNewlines) == commandFile.path else {
            return .notInstalled
        }

        if let wrapperData = try? boundedFileData(at: commandFile, maxBytes: 128 * 1024),
           let wrapperText = String(data: wrapperData, encoding: .utf8),
           let chained = extractPreviousCommand(fromWrapper: wrapperText, target: target),
           !chained.isEmpty {
            return .installedChained
        }
        return .installed
    }

    public func install(target: StatuslineBridgeTarget, verifySyntax: Bool = true) throws -> StatuslineBridgeInstallResult {
        guard !isSandboxed else {
            throw StatuslineBridgeError.sandboxRestricted
        }

        let fm = FileManager.default
        let settingsFile = settingsURL(for: target)
        let backupFile = backupURL(for: target)
        let commandFile = commandURL(for: target)
        let writerFile = writerURL(for: target)
        let outputFile = outputURL(for: target)

        var settingsDict: [String: Any] = [:]
        var backupCreated = false

        if fm.fileExists(atPath: settingsFile.path) {
            let existingData: Data
            do {
                existingData = try boundedFileData(at: settingsFile, maxBytes: 2 * 1024 * 1024)
            } catch {
                throw StatuslineBridgeError.writeFailed(error.localizedDescription)
            }

            let trimmedText = String(data: existingData, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !trimmedText.isEmpty {
                guard let parsed = try? JSONSerialization.jsonObject(with: existingData),
                      let dict = parsed as? [String: Any] else {
                    throw StatuslineBridgeError.invalidExistingSettingsJSON
                }
                settingsDict = dict
            }

            // Settings that already hold this bridge are not the ones to go back to.
            let currentCommand = (settingsDict["statusLine"] as? [String: Any])?["command"] as? String
            if currentCommand?.trimmingCharacters(in: .whitespacesAndNewlines) != commandFile.path, !fm.fileExists(atPath: backupFile.path) {
                do {
                    try fm.createDirectory(at: backupFile.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try existingData.write(to: backupFile, options: .atomic)
                    backupCreated = true
                } catch {
                    throw StatuslineBridgeError.writeFailed(error.localizedDescription)
                }
            }
        }

        let previousCommand = resolvePreviousCommand(
            settingsDict: settingsDict,
            commandFile: commandFile,
            target: target
        )

        do {
            try fm.createDirectory(at: appSupportDirectory, withIntermediateDirectories: true)
            try fm.createDirectory(at: settingsFile.deletingLastPathComponent(), withIntermediateDirectories: true)

            let writerSource = writerScript(for: target, outputPath: outputFile.path)
            try Data(writerSource.utf8).write(to: writerFile, options: .atomic)
            try fm.setAttributes([.posixPermissions: NSNumber(value: Int16(0o700))], ofItemAtPath: writerFile.path)

            let wrapperSource = wrapperScript(
                for: target,
                writerPath: writerFile.path,
                previousCommand: previousCommand
            )
            try Data(wrapperSource.utf8).write(to: commandFile, options: .atomic)
            try fm.setAttributes([.posixPermissions: NSNumber(value: Int16(0o700))], ofItemAtPath: commandFile.path)

            settingsDict["statusLine"] = [
                "type": "command",
                "command": commandFile.path
            ]
            let jsonData = try JSONSerialization.data(
                withJSONObject: settingsDict,
                options: [.prettyPrinted, .sortedKeys]
            )
            var outputData = jsonData
            outputData.append(0x0A)
            try outputData.write(to: settingsFile, options: .atomic)
        } catch let error as StatuslineBridgeError {
            throw error
        } catch {
            throw StatuslineBridgeError.writeFailed(error.localizedDescription)
        }

        if verifySyntax {
            try verifyInstalledScripts(commandPath: commandFile.path, writerPath: writerFile.path)
        }

        let chained = !(previousCommand?.isEmpty ?? true)
        return StatuslineBridgeInstallResult(
            target: target,
            status: chained ? .installedChained : .installed,
            backupCreated: backupCreated,
            chainedExistingCommand: chained,
            syntaxVerified: verifySyntax
        )
    }

    // MARK: - Helpers

    private func envVarName(for target: StatuslineBridgeTarget) -> String {
        switch target {
        case .claude: return "TOKENPILOT_CLAUDE_PREVIOUS_STATUSLINE"
        case .antigravity: return "TOKENPILOT_ANTIGRAVITY_PREVIOUS_STATUSLINE"
        }
    }

    private func resolvePreviousCommand(
        settingsDict: [String: Any],
        commandFile: URL,
        target: StatuslineBridgeTarget
    ) -> String? {
        if let existing = settingsDict["statusLine"] as? [String: Any],
           (existing["type"] as? String) == "command",
           let candidate = existing["command"] as? String {
            let trimmed = candidate.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, !trimmed.contains(commandFile.path) {
                return trimmed
            }
        }
        if let wrapperData = try? boundedFileData(at: commandFile, maxBytes: 128 * 1024),
           let existingWrapper = String(data: wrapperData, encoding: .utf8),
           let preserved = extractPreviousCommand(fromWrapper: existingWrapper, target: target),
           !preserved.isEmpty {
            return preserved
        }
        return nil
    }

    private func boundedFileData(at url: URL, maxBytes: Int) throws -> Data {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        return try handle.read(upToCount: maxBytes) ?? Data()
    }

    private func extractPreviousCommand(fromWrapper wrapper: String, target: StatuslineBridgeTarget) -> String? {
        let prefix = "export \(envVarName(for: target))="
        for rawLine in wrapper.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix(prefix) else { continue }
            let rawValue = String(line.dropFirst(prefix.count))
            let unquoted = unquoteShell(rawValue).trimmingCharacters(in: .whitespacesAndNewlines)
            return unquoted.isEmpty ? nil : unquoted
        }
        return nil
    }

    private func shellQuote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
    }

    private func unquoteShell(_ value: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("'"), trimmed.hasSuffix("'"), trimmed.count >= 2 {
            let inner = String(trimmed.dropFirst().dropLast())
            return inner.replacingOccurrences(of: "'\"'\"'", with: "'")
        }
        if trimmed.hasPrefix("\""), trimmed.hasSuffix("\""), trimmed.count >= 2 {
            return String(trimmed.dropFirst().dropLast())
        }
        return trimmed
    }

    private func wrapperScript(
        for target: StatuslineBridgeTarget,
        writerPath: String,
        previousCommand: String?
    ) -> String {
        let envVar = envVarName(for: target)
        let quotedPrevious = shellQuote(previousCommand ?? "")
        let quotedWriter = shellQuote(writerPath)
        return """
        #!/usr/bin/env bash
        export \(envVar)=\(quotedPrevious)
        exec python3 \(quotedWriter)
        """ + "\n"
    }

    private func pythonStringLiteral(_ value: String) -> String {
        let escaped = value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }

    private func writerScript(for target: StatuslineBridgeTarget, outputPath: String) -> String {
        let envVar = envVarName(for: target)
        let defaultTarget = pythonStringLiteral(outputPath)
        let fallbackLabel = target == .claude ? "Claude" : "Antigravity CLI"
        let tempPrefix = target == .claude ? ".claude-statusline-" : ".antigravity-statusline-"

        if target == .claude {
            return """
            #!/usr/bin/env python3
            import json
            import os
            import subprocess
            import sys
            import tempfile

            def safe_int(value):
                if isinstance(value, bool):
                    return 0
                try:
                    return max(int(value), 0)
                except (TypeError, ValueError):
                    return 0

            def safe_float(value):
                if isinstance(value, bool):
                    return None
                try:
                    return float(value)
                except (TypeError, ValueError):
                    return None

            def safe_text(value, limit=120):
                if isinstance(value, str):
                    text = value
                elif isinstance(value, (int, float)) and not isinstance(value, bool):
                    text = str(value)
                else:
                    return None
                text = " ".join(text.split())
                return text[:limit] if text else None

            def window(source):
                if not isinstance(source, dict):
                    return None
                used = safe_float(source.get("used_percentage"))
                if used is None:
                    remaining = safe_float(source.get("remaining_percentage"))
                    if remaining is not None:
                        used = max(0.0, min(100.0, 100.0 - remaining))
                if used is None:
                    return None
                out = {"used_percentage": max(0.0, min(100.0, used))}
                resets = safe_text(source.get("resets_at") or source.get("reset_at"), 64)
                if resets:
                    out["resets_at"] = resets
                return out

            raw = sys.stdin.read()
            try:
                data = json.loads(raw) if raw.strip() else {}
            except Exception:
                data = {}
            if not isinstance(data, dict):
                data = {}

            context = data.get("context_window") if isinstance(data.get("context_window"), dict) else {}
            usage = context.get("current_usage") if isinstance(context.get("current_usage"), dict) else {}
            model = data.get("model") if isinstance(data.get("model"), dict) else {}
            limits = data.get("rate_limits") if isinstance(data.get("rate_limits"), dict) else {}
            cost = data.get("cost") if isinstance(data.get("cost"), dict) else {}

            safe = {
                "model": {
                    "id": safe_text(model.get("id")),
                    "display_name": safe_text(model.get("display_name"))
                },
                "context_window": {
                    "used_percentage": safe_float(context.get("used_percentage")),
                    "current_usage": {
                        "input_tokens": safe_int(usage.get("input_tokens")),
                        "output_tokens": safe_int(usage.get("output_tokens")),
                        "cache_creation_input_tokens": safe_int(usage.get("cache_creation_input_tokens")),
                        "cache_read_input_tokens": safe_int(usage.get("cache_read_input_tokens"))
                    }
                }
            }

            rate_limits = {}
            for key in ("five_hour", "seven_day"):
                parsed = window(limits.get(key))
                if parsed:
                    rate_limits[key] = parsed
            if rate_limits:
                safe["rate_limits"] = rate_limits

            total_cost = safe_float(cost.get("total_cost_usd"))
            if total_cost is not None and total_cost >= 0:
                safe["cost"] = {"total_cost_usd": total_cost}

            target = os.environ.get("TOKENPILOT_STATUSLINE_OUTPUT") or \(defaultTarget)
            os.makedirs(os.path.dirname(target), exist_ok=True)
            fd, tmp = tempfile.mkstemp(prefix=\(pythonStringLiteral(tempPrefix)), suffix=".json", dir=os.path.dirname(target))
            with os.fdopen(fd, "w", encoding="utf-8") as handle:
                json.dump(safe, handle, ensure_ascii=False, separators=(",", ":"))
                handle.write(chr(10))
            os.replace(tmp, target)

            previous = os.environ.get(\(pythonStringLiteral(envVar)), "").strip()
            if previous:
                try:
                    result = subprocess.run(
                        ["/bin/sh", "-c", previous],
                        input=raw,
                        capture_output=True,
                        text=True,
                        timeout=5
                    )
                    sys.stdout.write(result.stdout)
                    sys.exit(0)
                except Exception:
                    pass

            current = safe["context_window"]["current_usage"]
            tokens = sum(safe_int(current[key]) for key in current)
            label = safe["model"]["display_name"] or safe["model"]["id"] or \(pythonStringLiteral(fallbackLabel))
            used = safe.get("rate_limits", {}).get("five_hour", {}).get("used_percentage")
            suffix = f" · 5h {used:.0f}%" if isinstance(used, float) else ""
            print(f"{label} · {tokens} tok{suffix}")
            """ + "\n"
        }

        return """
        #!/usr/bin/env python3
        import json
        import os
        import subprocess
        import sys
        import tempfile

        def safe_int(value):
            if isinstance(value, bool):
                return 0
            try:
                return max(int(value), 0)
            except (TypeError, ValueError):
                return 0

        def safe_float(value):
            if isinstance(value, bool):
                return None
            try:
                return float(value)
            except (TypeError, ValueError):
                return None

        def safe_text(value, limit=120):
            if isinstance(value, str):
                text = value
            elif isinstance(value, (int, float)) and not isinstance(value, bool):
                text = str(value)
            else:
                return None
            text = " ".join(text.split())
            return text[:limit] if text else None

        raw = sys.stdin.read()
        try:
            data = json.loads(raw) if raw.strip() else {}
        except Exception:
            data = {}
        if not isinstance(data, dict):
            data = {}

        context = data.get("context_window") if isinstance(data.get("context_window"), dict) else {}
        usage = context.get("current_usage") if isinstance(context.get("current_usage"), dict) else {}
        model = data.get("model") if isinstance(data.get("model"), dict) else {}
        safe = {
            "product": safe_text(data.get("product"), 64),
            "model": {
                "id": safe_text(model.get("id"), 120),
                "display_name": safe_text(model.get("display_name"), 120)
            },
            "context_window": {
                "total_input_tokens": safe_int(context.get("total_input_tokens")),
                "total_output_tokens": safe_int(context.get("total_output_tokens")),
                "context_window_size": safe_int(context.get("context_window_size")),
                "used_percentage": safe_float(context.get("used_percentage")),
                "remaining_percentage": safe_float(context.get("remaining_percentage")),
                "current_usage": {
                    "input_tokens": safe_int(usage.get("input_tokens")),
                    "output_tokens": safe_int(usage.get("output_tokens")),
                    "cache_creation_input_tokens": safe_int(usage.get("cache_creation_input_tokens")),
                    "cache_read_input_tokens": safe_int(usage.get("cache_read_input_tokens"))
                }
            }
        }

        target = os.environ.get("TOKENPILOT_STATUSLINE_OUTPUT") or \(defaultTarget)
        os.makedirs(os.path.dirname(target), exist_ok=True)
        fd, tmp = tempfile.mkstemp(prefix=\(pythonStringLiteral(tempPrefix)), suffix=".json", dir=os.path.dirname(target))
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump(safe, handle, ensure_ascii=False, separators=(",", ":"))
            handle.write(chr(10))
        os.replace(tmp, target)

        previous = os.environ.get(\(pythonStringLiteral(envVar)), "").strip()
        if previous:
            try:
                result = subprocess.run(
                    ["/bin/sh", "-c", previous],
                    input=raw,
                    capture_output=True,
                    text=True,
                    timeout=5
                )
                sys.stdout.write(result.stdout)
                sys.exit(0)
            except Exception:
                pass

        current = safe["context_window"]["current_usage"]
        tokens = sum(safe_int(current.get(key)) for key in current)
        label = safe["model"]["display_name"] or safe["model"]["id"] or \(pythonStringLiteral(fallbackLabel))
        print(f"{label} · {tokens} tok")
        """ + "\n"
    }

    private func verifyInstalledScripts(commandPath: String, writerPath: String) throws {
        try runCheckProcess(executable: "/bin/bash", arguments: ["-n", commandPath])
        try runCheckProcess(
            executable: "/usr/bin/env",
            arguments: ["python3", "-B", "-c", "import ast, sys; ast.parse(open(sys.argv[1], 'rb').read(), filename=sys.argv[1])", writerPath]
        )
    }

    private func runCheckProcess(executable: String, arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        let stderr = Pipe()
        process.standardError = stderr
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let errText = String(data: stderr.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? "exit \(process.terminationStatus)"
            throw StatuslineBridgeError.verificationFailed(TokenPilotPrivacyRedactor.redact(errText))
        }
    }
}
