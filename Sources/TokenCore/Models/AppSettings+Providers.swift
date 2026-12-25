import Foundation

// MARK: - AppSettings Provider Helpers
// Extracted from AppSettings core struct for maintainability.

extension AppSettings {
    public var enabledProviders: [Provider] {
        let legacyEnabled = Set(Provider.allCases.filter { isLegacyProviderFlagEnabled($0) })
        let monitoredEnabled = monitoredProviders.enabledProviders
        let effective = monitoredEnabled.isEmpty ? legacyEnabled : legacyEnabled.intersection(monitoredEnabled)
        var fallback = !effective.isEmpty ? effective : (!legacyEnabled.isEmpty ? legacyEnabled : (!monitoredEnabled.isEmpty ? monitoredEnabled : Self.defaultEnabledProviders))
        // Default-on migration for provider sets persisted before DeepSeek existed:
        // old monitoredProviders can contain every legacy provider but not the new case.
        if deepseekEnabled,
           !fallback.contains(.deepseek),
           monitoredEnabled.isSuperset(of: Set([Provider.claude, .codex, .gemini])) {
            fallback.insert(.deepseek)
        }
        // Default-on migration for provider sets persisted before opencode/Kiro existed. Such a set
        // cannot mention them at all, so absence carries no user intent and the explicit flag decides.
        // This must not require any other provider to be monitored: a user who had disabled Gemini or
        // monitored only one provider would otherwise never receive the new providers.
        for provider in [Provider.opencode, .kiro]
        where isLegacyProviderFlagEnabled(provider) && !fallback.contains(provider) && !monitoredEnabled.contains(provider) {
            fallback.insert(provider)
        }
        // xAI requires an explicit local selection and must never arrive through defaults.
        if xaiEnabled || monitoredEnabled.contains(.xai) {
            fallback.insert(.xai)
        } else {
            fallback.remove(.xai)
        }
        return Provider.allCases.filter { fallback.contains($0) }
    }

    public func isProviderEnabled(_ provider: Provider) -> Bool {
        enabledProviders.contains(provider)
    }

    public func localSourceBookmarkData(for provider: Provider) -> Data? {
        switch provider {
        case .claude:
            return claudeStatusFileBookmarkData
        case .gemini:
            return geminiTelemetrySourceBookmarkData
        case .codex, .deepseek, .xai, .opencode, .kiro, .jetbrains, .minimax, .zai, .openrouter, .commandcode:
            return nil
        }
    }

    public mutating func setLocalSourceBookmarkData(_ data: Data?, for provider: Provider) {
        switch provider {
        case .claude:
            claudeStatusFileBookmarkData = data
        case .gemini:
            geminiTelemetrySourceBookmarkData = data
        case .codex, .deepseek, .xai, .opencode, .kiro, .jetbrains, .minimax, .zai, .openrouter, .commandcode:
            break
        }
    }

    @discardableResult
    public mutating func setProviderEnabled(_ provider: Provider, isEnabled: Bool) -> Bool {
        var next = Set(enabledProviders)
        if isEnabled {
            next.insert(provider)
        } else {
            guard next.count > 1 else { return false }
            next.remove(provider)
        }
        applyEnabledProviders(next)
        return true
    }

    public mutating func normalizeProviderEnablement() {
        applyEnabledProviders(Set(enabledProviders))
    }

    // MARK: - Private helpers

    private static var defaultEnabledProviders: Set<Provider> {
        [.claude, .codex, .gemini, .deepseek]
    }


    private func isLegacyProviderFlagEnabled(_ provider: Provider) -> Bool {
        switch provider {
        case .claude: return claudeEnabled
        case .codex: return codexEnabled
        case .gemini: return geminiEnabled
        case .deepseek: return deepseekEnabled
        case .xai: return xaiEnabled
        case .opencode: return opencodeEnabled
        case .kiro: return kiroEnabled
        case .jetbrains: return jetbrainsEnabled
        case .minimax: return minimaxEnabled
        case .zai: return zaiEnabled
        case .openrouter: return openrouterEnabled
        case .commandcode: return commandcodeEnabled
        }
    }

    private mutating func applyEnabledProviders(_ providers: Set<Provider>) {
        let safeProviders = providers.isEmpty ? Self.defaultEnabledProviders : providers
        claudeEnabled = safeProviders.contains(.claude)
        codexEnabled = safeProviders.contains(.codex)
        geminiEnabled = safeProviders.contains(.gemini)
        deepseekEnabled = safeProviders.contains(.deepseek)
        xaiEnabled = safeProviders.contains(.xai)
        opencodeEnabled = safeProviders.contains(.opencode)
        kiroEnabled = safeProviders.contains(.kiro)
        jetbrainsEnabled = safeProviders.contains(.jetbrains)
        minimaxEnabled = safeProviders.contains(.minimax)
        zaiEnabled = safeProviders.contains(.zai)
        openrouterEnabled = safeProviders.contains(.openrouter)
        commandcodeEnabled = safeProviders.contains(.commandcode)
        monitoredProviders.enabledProviders = safeProviders
    }
}

extension AppSettings {
    /// Delivery needs two flags: the channel is chosen, and the service itself is on. The advanced window
    /// has a switch for each. The Inspector has one, so it has to stand for both.
    public var telegramAlertsEnabled: Bool {
        get { telegramNotificationsEnabled && telegram.isEnabled }
        set { telegramNotificationsEnabled = newValue; telegram.isEnabled = newValue }
    }

    public var discordAlertsEnabled: Bool {
        get { discordNotificationsEnabled && discord.isEnabled }
        set { discordNotificationsEnabled = newValue; discord.isEnabled = newValue }
    }

    /// The same settings with every lookup that relies on another tool's sign-in turned off, including the
    /// Codex limit hints, which start the Codex CLI. The sandboxed build uses these: it does not offer the
    /// lookups, and settings can arrive with consent in them.
    public func withoutCredentialLookups() -> AppSettings {
        var settings = self
        settings.experimentalUsage = ExperimentalUsageSettings()
        settings.xAI.experimentalOAuthWeeklyConsentVersion = nil
        settings.openCode.rateLimitConsentVersion = nil
        settings.kiro.usageLimitsConsentVersion = nil
        settings.codexManual.webConnectorEnabled = false
        return settings
    }

    /// The same settings with this Mac's own values taken from `other`: chosen folders, account details, pasted
    /// or typed readings, alert channels, and the consents to use another tool's sign-in. A backup leaves these
    /// out, and importing one does not change them.
    func keepingLocalValues(of other: AppSettings) -> AppSettings {
        var settings = self
        settings.claudeStatusFilePath = other.claudeStatusFilePath
        settings.claudeStatusFileBookmarkData = other.claudeStatusFileBookmarkData
        settings.geminiTelemetryLogPath = other.geminiTelemetryLogPath
        settings.geminiTelemetrySourceBookmarkData = other.geminiTelemetrySourceBookmarkData
        settings.monitoredProviders.customPaths = other.monitoredProviders.customPaths
        settings.monitoredProviders.customBookmarks = other.monitoredProviders.customBookmarks
        settings.codexManual = other.codexManual
        settings.deepseekAPIKeyConfigured = other.deepseekAPIKeyConfigured
        settings.deepSeekBalance = other.deepSeekBalance
        settings.deepSeekBalance.lowBalanceThreshold = deepSeekBalance.lowBalanceThreshold
        settings.xAI = other.xAI
        settings.xAI.managementAPILookbackDays = xAI.managementAPILookbackDays
        settings.xAI.prepaidBalanceAlertsEnabled = xAI.prepaidBalanceAlertsEnabled
        settings.xAI.prepaidBalanceAlertThresholdUSD = xAI.prepaidBalanceAlertThresholdUSD
        settings.globalNotificationsEnabled = other.globalNotificationsEnabled
        settings.telegramNotificationsEnabled = other.telegramNotificationsEnabled
        settings.telegram = other.telegram
        settings.discordNotificationsEnabled = other.discordNotificationsEnabled
        settings.discord = other.discord
        settings.experimentalUsage = other.experimentalUsage
        settings.openCode = other.openCode
        settings.kiro = other.kiro
        return settings
    }

    /// Turns off each provider that is off in `current` and would send a request once on: those with an API key
    /// of their own, and those whose lookup was consented to on this Mac.
    mutating func leaveOffProvidersThatSendRequests(offIn current: AppSettings) {
        var sending: Set<Provider> = [.deepseek, .minimax, .zai, .openrouter]
        if current.claudeUsageProbeEnabled { sending.insert(.claude) }
        if current.codexUsageProbeEnabled || current.codexManual.webConnectorEnabled { sending.insert(.codex) }
        if current.grokTierProbeEnabled || current.xAI.experimentalOAuthWeeklyConsentVersion != nil { sending.insert(.xai) }
        if current.openCode.rateLimitProbeEnabled { sending.insert(.opencode) }
        if current.kiro.usageLimitsEnabled { sending.insert(.kiro) }
        let kept = Set(enabledProviders).subtracting(sending.subtracting(current.enabledProviders))
        applyEnabledProviders(kept.isEmpty ? Set(current.enabledProviders) : kept)
    }

    public var claudeUsageProbeEnabled: Bool {
        experimentalUsage.claudeProbeEnabled
    }

    public var codexUsageProbeEnabled: Bool {
        experimentalUsage.codexProbeEnabled
    }

    public var grokTierProbeEnabled: Bool {
        experimentalUsage.grokTierProbeEnabled
    }
}
