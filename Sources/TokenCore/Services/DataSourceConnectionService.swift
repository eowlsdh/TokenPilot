import Foundation

public final class DataSourceConnectionService: @unchecked Sendable {
    public struct AutoDetectionResult: Sendable {
        public var settings: AppSettings
        public var adoptedProviders: [Provider]

        public init(settings: AppSettings, adoptedProviders: [Provider]) {
            self.settings = settings
            self.adoptedProviders = adoptedProviders
        }
    }

    private let pathResolver: DefaultPathResolver
    private let fileManager: FileManager
    private let executionCapability: XAIExecutionCapability

    public init(
        pathResolver: DefaultPathResolver = DefaultPathResolver(),
        fileManager: FileManager = .default,
        executionCapability: XAIExecutionCapability = .current
    ) {
        self.pathResolver = pathResolver
        self.fileManager = fileManager
        self.executionCapability = executionCapability
    }

    public func checkAll(settings: AppSettings) async -> [ProviderDataSource] {
        await checkAll(settings: settings, existingSnapshots: [:])
    }

    public func checkAll(settings: AppSettings, existingSnapshots: [Provider: ProviderSnapshot]) async -> [ProviderDataSource] {
        var sources: [ProviderDataSource] = []
        for provider in Provider.allCases {
            sources.append(await check(settings: settings, provider: provider, existingSnapshot: existingSnapshots[provider]))
        }
        return sources
    }

    public func check(settings: AppSettings, provider: Provider) async -> ProviderDataSource {
        await check(settings: settings, provider: provider, existingSnapshot: nil)
    }

    public func check(settings: AppSettings, provider: Provider, existingSnapshot: ProviderSnapshot?) async -> ProviderDataSource {
        let settings = executionCapability.isSandboxed ? settings.withoutCredentialLookups() : settings
        if provider == .xai {
            return classifyXAI(settings: settings)
        }
        let candidates = pathCandidates(settings: settings, provider: provider)
        guard settings.isProviderEnabled(provider) else {
            return ProviderDataSource(
                provider: provider,
                isEnabled: false,
                mode: .disabled,
                detectedPaths: candidates,
                customPath: configuredPath(settings: settings, provider: provider),
                lastScanAt: Date(),
                status: .disabled,
                confidence: .low,
                statusMessage: "Disabled"
            )
        }

        switch provider {
        case .claude:
            let projectRoots = claudeProjectRoots(from: candidates)
            let useProjectFallback = shouldUseClaudeProjectFallback(settings: settings)
            let snapshot: ProviderSnapshot
            if let existingSnapshot {
                snapshot = existingSnapshot
            } else {
                snapshot = await ClaudeStatuslineAdapter(
                    connectedFileURL: pathResolver.claudeStatuslineURL,
                    fallbackProjectRoots: useProjectFallback && !projectRoots.isEmpty ? projectRoots : nil
                ).snapshot(settings: settings)
            }
            return classifyFileBackedProvider(
                provider: provider,
                settings: settings,
                candidates: candidates,
                relevantKinds: useProjectFallback ? ["statusline", "projects", "config_projects"] : ["statusline"],
                snapshot: snapshot
            )
        case .gemini:
            let geminiSources = geminiInputURLs(from: candidates)
            let snapshot: ProviderSnapshot
            if let existingSnapshot {
                snapshot = existingSnapshot
            } else {
                snapshot = await GeminiTelemetryAdapter(logURLs: geminiSources).snapshot(settings: settings)
            }
            return classifyFileBackedProvider(
                provider: provider,
                settings: settings,
                candidates: candidates,
                relevantKinds: ["antigravity_statusline", "telemetry", "tmp", "history"],
                snapshot: snapshot
            )
        case .codex:
            let roots = codexSessionRoots(from: candidates)
            let snapshot: ProviderSnapshot
            if let existingSnapshot {
                snapshot = existingSnapshot
            } else {
                snapshot = await CodexLocalSessionAdapter(sessionRoots: roots.isEmpty ? nil : roots).snapshot(settings: settings)
            }
            return classifyCodex(settings: settings, candidates: candidates, snapshot: snapshot)
        case .deepseek:
            return classifyDeepSeek(settings: settings)
        case .xai:
            return classifyXAI(settings: settings)
        case .opencode:
            let databases = openCodeDatabaseURLs(from: candidates)
            let legacyRoots = openCodeLegacyRoots(from: candidates)
            let snapshot: ProviderSnapshot
            if let existingSnapshot {
                snapshot = existingSnapshot
            } else {
                snapshot = await OpenCodeSessionAdapter(
                    databaseURLs: databases.isEmpty ? nil : databases,
                    legacyMessageRoots: legacyRoots.isEmpty ? nil : legacyRoots
                ).snapshot(settings: settings)
            }
            return classifyFileBackedProvider(
                provider: provider,
                settings: settings,
                candidates: candidates,
                relevantKinds: ["database", "database_next", "legacy_messages"],
                snapshot: snapshot
            )
        case .kiro:
            let roots = kiroSessionRoots(from: candidates)
            let snapshot: ProviderSnapshot
            if let existingSnapshot {
                snapshot = existingSnapshot
            } else {
                snapshot = await KiroLocalSessionAdapter(
                    sessionRoots: roots.isEmpty ? nil : roots
                ).snapshot(settings: settings)
            }
            return classifyFileBackedProvider(
                provider: provider,
                settings: settings,
                candidates: candidates,
                relevantKinds: ["ide_sessions", "cli_sessions"],
                snapshot: snapshot
            )
        case .commandcode:
            let roots = commandCodeProjectRoots(from: candidates)
            let snapshot: ProviderSnapshot
            if let existingSnapshot {
                snapshot = existingSnapshot
            } else {
                snapshot = await CommandCodeLocalSessionAdapter(
                    projectRoots: roots.isEmpty ? nil : roots
                ).snapshot(settings: settings)
            }
            return classifyFileBackedProvider(
                provider: provider,
                settings: settings,
                candidates: candidates,
                relevantKinds: ["projects"],
                snapshot: snapshot
            )
        case .jetbrains, .minimax, .zai, .openrouter:
            return classifyCredentialBackedProvider(provider: provider, settings: settings)
        }
    }

    private func commandCodeProjectRoots(from candidates: [ProviderPathCandidate]) -> [URL] {
        candidates
            .filter { $0.provider == .commandcode && $0.kind == "projects" && $0.exists }
            .map { URL(fileURLWithPath: $0.path) }
    }

    private func openCodeDatabaseURLs(from candidates: [ProviderPathCandidate]) -> [URL] {
        candidates
            .filter { ["database", "database_next"].contains($0.kind) && $0.exists && $0.readable }
            .map { URL(fileURLWithPath: $0.path) }
    }

    private func openCodeLegacyRoots(from candidates: [ProviderPathCandidate]) -> [URL] {
        candidates
            .filter { $0.kind == "legacy_messages" && $0.exists && $0.readable }
            .map { URL(fileURLWithPath: $0.path, isDirectory: true) }
    }

    private func kiroSessionRoots(from candidates: [ProviderPathCandidate]) -> [URL] {
        candidates
            .filter { ["ide_sessions", "cli_sessions"].contains($0.kind) && $0.exists && $0.readable }
            .map { URL(fileURLWithPath: $0.path, isDirectory: true) }
    }

    public func preferredUsablePath(in source: ProviderDataSource) -> String? {
        let preferredKinds: [String]
        switch source.provider {
        case .claude: preferredKinds = ["statusline", "projects", "config_projects"]
        case .gemini: preferredKinds = ["antigravity_statusline"]
        case .codex: preferredKinds = ["sessions", "archived_sessions", "history", "root"]
        case .opencode: preferredKinds = ["database", "database_next", "legacy_messages"]
        case .kiro: preferredKinds = ["ide_sessions", "cli_sessions", "root"]
        case .commandcode: preferredKinds = ["projects", "root"]
        case .deepseek, .xai, .jetbrains, .minimax, .zai, .openrouter: preferredKinds = []
        }

        return source.detectedPaths.first {
            preferredKinds.contains($0.kind) && $0.exists && $0.readable
        }?.path
    }

    public func applyingPreferredDetectedSources(settings: AppSettings, sources: [ProviderDataSource]) -> AutoDetectionResult {
        var next = settings
        var adopted: [Provider] = []

        for source in sources {
            guard source.isEnabled,
                  source.status != .disabled,
                  let path = preferredUsablePath(in: source) else { continue }

            switch source.provider {
            case .claude:
                if shouldAdoptDetectedPath(current: next.claudeStatusFilePath, defaultPath: AppSettings().claudeStatusFilePath, detected: path) {
                    next.claudeStatusFilePath = path
                    next.claudeStatusFileBookmarkData = nil
                    adopted.append(.claude)
                }
            case .gemini:
                if shouldAdoptDetectedPath(current: next.geminiTelemetryLogPath, defaultPath: AppSettings().geminiTelemetryLogPath, detected: path) {
                    next.geminiTelemetryLogPath = path
                    next.geminiTelemetrySourceBookmarkData = nil
                    adopted.append(.gemini)
                }
            case .codex, .deepseek, .xai, .opencode, .kiro, .jetbrains, .minimax, .zai, .openrouter, .commandcode:
                // Codex/opencode/Kiro read their own default session roots; DeepSeek/xAI use Keychain/local setup instead of token paths.
                continue
            }
        }

        return AutoDetectionResult(settings: next, adoptedProviders: adopted)
    }

    private func classifyFileBackedProvider(
        provider: Provider,
        settings: AppSettings,
        candidates: [ProviderPathCandidate],
        relevantKinds: Set<String>,
        snapshot: ProviderSnapshot
    ) -> ProviderDataSource {
        let configured = configuredPath(settings: settings, provider: provider)
        let fileCandidate = bestFileCandidate(provider: provider, configuredPath: configured, candidates: candidates, relevantKinds: relevantKinds)
        let now = Date()

        // The candidates are the default and configured paths. A folder the user granted is not one of
        // them, so in the sandbox they stay unreadable while the adapter reads the granted folder.
        if snapshotHasUsableData(snapshot) || canReadGrantedSource(provider: provider, settings: settings) {
            return readableSource(provider: provider, configured: configured, candidates: candidates, snapshot: snapshot, now: now)
        }

        guard let fileCandidate, !fileCandidate.path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return ProviderDataSource(
                provider: provider,
                detectedPaths: candidates,
                customPath: configured,
                lastScanAt: now,
                status: .notFound,
                confidence: .low,
                statusMessage: provider == .claude ? "Claude status file not found" : "Antigravity statusline or Gemini telemetry not found"
            )
        }

        guard fileCandidate.exists else {
            return ProviderDataSource(
                provider: provider,
                detectedPaths: candidates,
                customPath: configured,
                lastScanAt: now,
                status: .notFound,
                confidence: .low,
                statusMessage: provider == .claude ? "Claude status file not found" : "Antigravity statusline or Gemini telemetry not found"
            )
        }

        guard fileCandidate.readable else {
            return ProviderDataSource(
                provider: provider,
                detectedPaths: candidates,
                customPath: configured,
                lastScanAt: now,
                status: .permissionDenied,
                confidence: .low,
                statusMessage: "File exists but cannot be read"
            )
        }

        return readableSource(provider: provider, configured: configured, candidates: candidates, snapshot: snapshot, now: now)
    }

    /// True when the user picked a source for this provider in the Inspector and it can be read now.
    private func canReadGrantedSource(provider: Provider, settings: AppSettings) -> Bool {
        let resolution = ProviderSourceAccess.resolve(provider: provider, settings: settings, defaults: [])
        defer { resolution.release() }
        return resolution.roots.contains { fileManager.isReadableFile(atPath: $0.path) }
    }

    /// What the adapter made of a source it could open.
    private func readableSource(
        provider: Provider,
        configured: String?,
        candidates: [ProviderPathCandidate],
        snapshot: ProviderSnapshot,
        now: Date
    ) -> ProviderDataSource {
        let message = snapshot.statusMessage ?? "Connected"
        let lowered = message.lowercased()
        let status: ProviderDataSourceStatus
        if lowered.contains("invalid json") || lowered.contains("invalid format") {
            status = .invalidFormat
        } else if lowered.contains("could not be read") {
            status = .permissionDenied
        } else if lowered.contains("no rate limit data") || lowered.contains("no gemini_cli.api_response") || lowered.contains("no usable") {
            status = .noUsableData
        } else if snapshot.isStale {
            status = .stale
        } else if snapshotHasUsableData(snapshot) {
            status = .connected
        } else {
            status = .noUsableData
        }

        return ProviderDataSource(
            provider: provider,
            isEnabled: true,
            mode: configured == nil ? .auto : .custom,
            detectedPaths: candidates,
            customPath: configured,
            lastScanAt: now,
            status: status,
            confidence: snapshot.confidence,
            statusMessage: message
        )
    }

    private func classifyCodex(settings: AppSettings, candidates: [ProviderPathCandidate], snapshot: ProviderSnapshot) -> ProviderDataSource {
        let manual = settings.codexManual
        let hasPastedStatus = !manual.pastedStatusOutput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasValues = manual.fiveHourUsagePercentage > 0 || manual.weeklyUsagePercentage > 0
        let hasReset = !manual.resetTimeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasPlan = !manual.planLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && manual.planLabel.lowercased() != "manual"
        let hasNotes = !manual.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let hasManualData = manual.webConnectorEnabled || manual.webSnapshotEnabled || hasPastedStatus || hasValues || hasReset || hasPlan || hasNotes
        let detectedCodexPath = candidates.first { candidate in
            ["sessions", "archived_sessions", "history", "root"].contains(candidate.kind) && candidate.exists && candidate.readable
        }
        if snapshot.dataSource == .webUsage, snapshotHasUsableData(snapshot) {
            return ProviderDataSource(
                provider: .codex,
                isEnabled: settings.isProviderEnabled(.codex),
                mode: .auto,
                detectedPaths: candidates,
                customPath: nil,
                lastScanAt: Date(),
                status: .connected,
                confidence: snapshot.confidence,
                statusMessage: snapshot.statusMessage ?? "Connected · Codex limit hints"
            )
        }

        if snapshot.dataSource == .localLog, snapshotHasUsableData(snapshot) {
            return ProviderDataSource(
                provider: .codex,
                isEnabled: settings.isProviderEnabled(.codex),
                mode: .auto,
                detectedPaths: candidates,
                customPath: nil,
                lastScanAt: Date(),
                status: snapshot.isStale ? .stale : .connected,
                confidence: snapshot.confidence,
                statusMessage: snapshot.statusMessage ?? "Connected · local Codex usage"
            )
        }

        let statusMessage: String
        if hasManualData {
            statusMessage = snapshot.statusMessage ?? "Manual estimate ready (est.)"
        } else if detectedCodexPath != nil {
            statusMessage = "Codex local folder detected · no token_count rows yet"
        } else {
            statusMessage = "Manual mode · paste /status or enter estimates"
        }

        return ProviderDataSource(
            provider: .codex,
            isEnabled: settings.isProviderEnabled(.codex),
            mode: .custom,
            detectedPaths: candidates,
            customPath: nil,
            lastScanAt: Date(),
            status: hasManualData ? .estimated : (detectedCodexPath != nil ? .noUsableData : .manual),
            confidence: snapshot.confidence,
            statusMessage: statusMessage
        )
    }


    private func classifyDeepSeek(settings: AppSettings) -> ProviderDataSource {
        ProviderDataSource(
            provider: .deepseek,
            isEnabled: settings.deepseekEnabled,
            mode: settings.deepseekAPIKeyConfigured ? .auto : .custom,
            detectedPaths: [],
            customPath: nil,
            lastScanAt: Date(),
            status: settings.deepseekAPIKeyConfigured ? .connected : .manual,
            confidence: settings.deepseekAPIKeyConfigured ? .medium : .manual,
            statusMessage: settings.deepseekAPIKeyConfigured ? "API key saved in Keychain" : "API key required"
        )
    }

    private func classifyXAI(settings: AppSettings) -> ProviderDataSource {
        let now = Date()
        guard settings.xaiEnabled && settings.isProviderEnabled(.xai) else {
            return ProviderDataSource(
                provider: .xai,
                isEnabled: false,
                mode: .disabled,
                detectedPaths: [],
                customPath: nil,
                lastScanAt: now,
                status: .disabled,
                confidence: .low,
                statusMessage: "Disabled"
            )
        }

        let hasManagementKey = settings.xAI.managementAPIKeyConfigured
        let hasTeamID = !settings.xAI.teamID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let message: String
        if hasManagementKey && hasTeamID {
            message = "Management authentication unconfirmed"
        } else if hasManagementKey {
            message = "Setup needed · local team ID required"
        } else if hasTeamID {
            message = "Setup needed · management key required in Keychain"
        } else {
            message = "Setup needed · save management key in Keychain and local team ID"
        }

        return ProviderDataSource(
            provider: .xai,
            isEnabled: true,
            mode: .custom,
            detectedPaths: [],
            customPath: nil,
            lastScanAt: now,
            status: .manual,
            confidence: .manual,
            statusMessage: message
        )
    }

    private func classifyCredentialBackedProvider(provider: Provider, settings: AppSettings) -> ProviderDataSource {
        let configured = isAPIKeyConfigured(provider: provider, settings: settings)
        return ProviderDataSource(
            provider: provider,
            isEnabled: settings.isProviderEnabled(provider),
            mode: configured ? .auto : .custom,
            detectedPaths: [],
            customPath: nil,
            lastScanAt: Date(),
            status: settings.isProviderEnabled(provider) ? (configured ? .connected : .manual) : .disabled,
            confidence: configured ? .medium : .manual,
            statusMessage: configured ? "API key saved in Keychain" : "API key required"
        )
    }

    private func isAPIKeyConfigured(provider: Provider, settings: AppSettings) -> Bool {
        switch provider {
        case .minimax, .zai, .openrouter:
            let account = "\(provider.rawValue).apiKey"
            return (try? KeychainService().containsSecret(account: account)) ?? false
        default:
            return false
        }
    }

    private func codexSessionRoots(from candidates: [ProviderPathCandidate]) -> [URL] {
        candidates
            .filter { ["sessions", "archived_sessions"].contains($0.kind) && $0.exists && $0.readable }
            .map { URL(fileURLWithPath: $0.path, isDirectory: true) }
    }

    private func snapshotHasUsableData(_ snapshot: ProviderSnapshot) -> Bool {
        snapshot.primaryUsedPercent != nil ||
        snapshot.dailyRequestsUsed != nil ||
        snapshot.todayTokens > 0 ||
        snapshot.contextWindowUsedPercent != nil ||
        !snapshot.events.isEmpty
    }

    private func bestFileCandidate(
        provider: Provider,
        configuredPath: String?,
        candidates: [ProviderPathCandidate],
        relevantKinds: Set<String>
    ) -> ProviderPathCandidate? {
        let expandedConfigured = configuredPath.map(expandTilde)
        if let expandedConfigured,
           let configuredCandidate = candidates.first(where: { $0.path == expandedConfigured && relevantKinds.contains($0.kind) }) {
            if configuredCandidate.exists || !candidates.contains(where: { relevantKinds.contains($0.kind) && $0.exists }) {
                return configuredCandidate
            }
        }
        if let existing = candidates.first(where: { relevantKinds.contains($0.kind) && $0.exists }) {
            return existing
        }
        return candidates.first(where: { relevantKinds.contains($0.kind) })
    }

    private func pathCandidates(settings: AppSettings, provider: Provider) -> [ProviderPathCandidate] {
        var candidates: [ProviderPathCandidate] = []
        if let configured = configuredPath(settings: settings, provider: provider) {
            candidates.append(makeConfiguredCandidate(
                provider: provider,
                path: configured,
                bookmarkData: settings.localSourceBookmarkData(for: provider)
            ))
        }
        candidates.append(contentsOf: pathResolver.resolveDefaultPaths(for: provider))
        return deduplicated(candidates)
    }

    private func claudeProjectRoots(from candidates: [ProviderPathCandidate]) -> [URL] {
        candidates
            .filter { ["projects", "config_projects"].contains($0.kind) && $0.exists && $0.readable }
            .map { URL(fileURLWithPath: $0.path, isDirectory: true) }
    }

    private func geminiInputURLs(from candidates: [ProviderPathCandidate]) -> [URL] {
        candidates
            .filter { ["antigravity_statusline", "telemetry", "tmp", "history"].contains($0.kind) && $0.exists && $0.readable }
            .map { URL(fileURLWithPath: $0.path, isDirectory: ["tmp", "history"].contains($0.kind)) }
    }

    private func shouldUseClaudeProjectFallback(settings: AppSettings) -> Bool {
        let configured = URL(fileURLWithPath: expandTilde(settings.claudeStatusFilePath)).standardizedFileURL.path
        let defaultPath = URL(fileURLWithPath: expandTilde(AppSettings().claudeStatusFilePath)).standardizedFileURL.path
        return configured == defaultPath || !fileManager.fileExists(atPath: configured)
    }

    private func shouldAdoptDetectedPath(current: String, defaultPath: String, detected: String) -> Bool {
        let currentTrimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !detected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        let expandedCurrent = currentTrimmed.isEmpty ? "" : URL(fileURLWithPath: expandTilde(currentTrimmed)).standardizedFileURL.path
        let expandedDefault = URL(fileURLWithPath: expandTilde(defaultPath)).standardizedFileURL.path
        let expandedDetected = URL(fileURLWithPath: expandTilde(detected)).standardizedFileURL.path
        if expandedCurrent == expandedDetected { return false }
        if currentTrimmed.isEmpty { return true }
        if expandedCurrent == expandedDefault { return true }
        return !fileManager.fileExists(atPath: expandedCurrent)
    }

    private func configuredPath(settings: AppSettings, provider: Provider) -> String? {
        switch provider {
        case .claude:
            let path = settings.claudeStatusFilePath.trimmingCharacters(in: .whitespacesAndNewlines)
            return path.isEmpty ? nil : path
        case .gemini:
            let path = settings.geminiTelemetryLogPath.trimmingCharacters(in: .whitespacesAndNewlines)
            return path.isEmpty ? nil : path
        case .codex, .deepseek, .xai, .opencode, .kiro, .jetbrains, .minimax, .zai, .openrouter, .commandcode:
            return nil
        }
    }

    private func makeConfiguredCandidate(provider: Provider, path: String, bookmarkData: Data?) -> ProviderPathCandidate {
        let expanded = expandTilde(path)
        let fallbackURL = URL(fileURLWithPath: expanded)
        let scopedAccess = TokenPilotSecurityScopedBookmarks.resolveIfAvailable(bookmarkData: bookmarkData, fallbackURL: fallbackURL)
        defer { scopedAccess.stop() }
        let resolvedPath = scopedAccess.url.path
        let exists = fileManager.fileExists(atPath: resolvedPath)
        let kind: String
        switch provider {
        case .claude:
            kind = "statusline"
        case .gemini:
            let name = URL(fileURLWithPath: resolvedPath).lastPathComponent.lowercased()
            kind = name == "antigravity-statusline.json" || resolvedPath.lowercased().contains("/antigravity-statusline") ? "antigravity_statusline" : "telemetry"
        case .codex, .deepseek, .xai, .opencode, .kiro, .jetbrains, .minimax, .zai, .openrouter, .commandcode:
            kind = "manual"
        }
        return ProviderPathCandidate(
            provider: provider,
            kind: kind,
            path: resolvedPath,
            source: bookmarkData == nil ? "configured" : "configured-bookmark",
            exists: exists,
            readable: exists && fileManager.isReadableFile(atPath: resolvedPath),
            confidence: .high,
            notes: exists ? nil : "Configured file not found"
        )
    }

    private func deduplicated(_ candidates: [ProviderPathCandidate]) -> [ProviderPathCandidate] {
        var seen = Set<String>()
        return candidates.filter { candidate in
            let key = "\(candidate.provider.rawValue)|\(candidate.kind)|\(candidate.path)"
            return seen.insert(key).inserted
        }
    }
}
