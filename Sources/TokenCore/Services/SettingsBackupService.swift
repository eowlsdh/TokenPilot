import Foundation
import os

public enum SettingsBackupError: Error, Equatable, Sendable, LocalizedError {
    case invalidPayload

    public var errorDescription: String? {
        switch self {
        case .invalidPayload:
            return "The settings backup file could not be read."
        }
    }
}

/// Exports/imports `AppSettings` as JSON for backup or machine migration.
///
/// Benchmarked against toktrack/codeburn settings-file workflows. Actual
/// credentials (bot tokens, webhooks, DeepSeek/xAI API keys) live in the
/// Keychain and are never part of `AppSettings`, so they are inherently
/// excluded from the backup. What belongs to this Mac — chosen folders, account
/// details, alert channels, consents — is left out as well (`AppSettings.keepingLocalValues`).
public struct SettingsBackupService: Sendable {
    public init() {}

    /// Serializes settings for backup, with this Mac's own values at their defaults.
    public func exportData(settings: AppSettings) throws -> Data {
        let scrubbed = settings.keepingLocalValues(of: AppSettings())
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(scrubbed)
    }

    /// Decodes settings from a backup payload, normalizing legacy/missing
    /// fields through `AppSettings`'s own decoder. This Mac's own values stay as they are in
    /// `current`, so a file from someone else cannot turn on a lookup or an outside alert.
    public func importSettings(from data: Data, current: AppSettings) throws -> AppSettings {
        let decoder = JSONDecoder()
        do {
            var settings = try decoder.decode(AppSettings.self, from: data).keepingLocalValues(of: current)
            settings.leaveOffProvidersThatSendRequests(offIn: current)
            return settings
        } catch {
            throw SettingsBackupError.invalidPayload
        }
    }
}
