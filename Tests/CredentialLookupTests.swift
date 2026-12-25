import Foundation
import os
import XCTest
@testable import TokenCore

/// The opt-in lookups rely on another tool's sign-in. The App Store build does not have them.
final class CredentialLookupTests: XCTestCase {
    private final class RecordingAdapter: ProviderRefreshAdapter {
        let provider: Provider
        private let received = OSAllocatedUnfairLock<AppSettings?>(initialState: nil)
        var settings: AppSettings? { received.withLock { $0 } }

        init(_ provider: Provider) {
            self.provider = provider
        }

        func refresh(settings: AppSettings, now: Date) async -> ProviderRefreshResult {
            received.withLock { $0 = settings }
            return ProviderRefreshResult(
                snapshot: ProviderSnapshot(provider: provider, updatedAt: now, confidence: .low, dataSource: .localLog),
                capacityObservations: [],
                observedAt: now
            )
        }
    }

    private var consented: AppSettings {
        var settings = AppSettings(showMockDataWhenDisconnected: false)
        settings.experimentalUsage = ExperimentalUsageSettings(claudeConsentVersion: 1, codexConsentVersion: 1, grokTierConsentVersion: 1)
        settings.xAI.experimentalOAuthWeeklyConsentVersion = XAISettings.experimentalOAuthWeeklyConsentVersionCurrent
        settings.xAI.teamID = "team"
        settings.openCode = OpenCodeSettings(rateLimitConsentVersion: 1)
        settings.kiro = KiroSettings(usageLimitsConsentVersion: 1)
        settings.codexManual = CodexManualSettings(notes: "kept", webConnectorEnabled: true)
        return settings
    }

    private func lookups(_ settings: AppSettings) -> [Bool] {
        [
            settings.claudeUsageProbeEnabled,
            settings.codexUsageProbeEnabled,
            settings.grokTierProbeEnabled,
            settings.xAI.experimentalOAuthWeeklyConsentVersion != nil,
            settings.openCode.rateLimitProbeEnabled,
            settings.kiro.usageLimitsEnabled,
            settings.codexManual.webConnectorEnabled
        ]
    }

    /// Settings can come from a build that offered the lookups, so hiding the switches is not enough.
    func testASandboxedRefreshNeverPassesConsentOn() async throws {
        for (sandboxed, expected) in [(true, false), (false, true)] {
            let adapter = RecordingAdapter(.claude)
            _ = await UsageStore(
                refreshAdapters: [adapter],
                executionCapability: XAIExecutionCapability(isSandboxed: sandboxed)
            ).refresh(settings: consented)

            let received = try XCTUnwrap(adapter.settings)
            XCTAssertEqual(lookups(received), Array(repeating: expected, count: 7), "sandboxed: \(sandboxed)")
        }
    }

    func testOnlyTheConsentIsDropped() {
        var expected = consented
        expected.experimentalUsage = ExperimentalUsageSettings()
        expected.xAI.experimentalOAuthWeeklyConsentVersion = nil
        expected.openCode.rateLimitConsentVersion = nil
        expected.kiro.usageLimitsConsentVersion = nil
        expected.codexManual.webConnectorEnabled = false

        XCTAssertEqual(consented.withoutCredentialLookups(), expected)
        XCTAssertEqual(consented.withoutCredentialLookups().xAI.teamID, "team")
        XCTAssertEqual(consented.withoutCredentialLookups().codexManual.notes, "kept")
    }

    /// "Check connection" reads through its own adapters, and with the hints on it would start the Codex CLI.
    func testASandboxedConnectionCheckIgnoresTheCodexHints() async {
        var settings = AppSettings(showMockDataWhenDisconnected: false)
        settings.codexManual = CodexManualSettings(webConnectorEnabled: true)
        let empty = ProviderSnapshot(provider: .codex, confidence: .low, dataSource: .localLog)

        for (sandboxed, counts) in [(true, false), (false, true)] {
            let service = DataSourceConnectionService(executionCapability: XAIExecutionCapability(isSandboxed: sandboxed))
            let source = await service.check(settings: settings, provider: .codex, existingSnapshot: empty)
            XCTAssertEqual(source.status == .estimated, counts, "sandboxed: \(sandboxed)")
        }
    }
}
