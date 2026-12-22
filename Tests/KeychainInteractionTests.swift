import os
import Security
import XCTest
@testable import TokenCore

/// macOS asks before it hands a saved secret to an app whose signature it does not recognise, which
/// is every ad-hoc build after every update. Reading the item again asks again, and a refresh every
/// few minutes read four of them.
final class KeychainInteractionTests: XCTestCase {
    private final class SpyBackend: KeychainBackend {
        struct State {
            var secret: String?
            var status: OSStatus?
            var reads = 0
            var duringRead: (@Sendable () -> Void)?
        }

        private let state: OSAllocatedUnfairLock<State>
        var reads: Int { state.withLock { $0.reads } }

        init(secret: String? = "saved-key", status: OSStatus? = nil) {
            state = OSAllocatedUnfairLock(initialState: State(secret: secret, status: status))
        }

        func answer(secret: String?, status: OSStatus? = nil) {
            state.withLock { $0.secret = secret; $0.status = status }
        }

        func duringNextRead(_ action: @escaping @Sendable () -> Void) {
            state.withLock { $0.duringRead = action }
        }

        func saveSecret(_ secret: String, service: String, account: String) throws {
            answer(secret: secret)
        }

        func readSecret(service: String, account: String) throws -> String? {
            let (secret, status, action) = state.withLock { state in
                state.reads += 1
                defer { state.duringRead = nil }
                return (state.secret, state.status, state.duringRead)
            }
            action?()
            if let status { throw KeychainError.unhandledStatus(status) }
            return secret
        }

        func containsSecret(service: String, account: String) throws -> Bool {
            state.withLock { $0.secret != nil }
        }

        func deleteSecret(service: String, account: String, ignoreMissing: Bool) throws {
            answer(secret: nil)
        }
    }

    private struct UnreachableHTTP: MiniMaxUsageHTTPClient, ZAIUsageHTTPClient, OpenRouterHTTPClient, DeepSeekBalanceHTTPClient {
        func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
            XCTFail("a key that could not be read must not lead to a request")
            throw URLError(.cancelled)
        }
    }

    private func service(_ spy: SpyBackend) -> KeychainService {
        KeychainService(service: "com.tokenpilot.tests", backend: RememberingKeychainBackend(base: spy))
    }

    // MARK: - Asking once

    func testASecretIsReadOncePerLaunch() throws {
        let spy = SpyBackend()
        let keychain = service(spy)

        for _ in 0..<3 {
            XCTAssertEqual(try keychain.readSecret(account: "a"), "saved-key")
        }
        XCTAssertEqual(spy.reads, 1)

        _ = try keychain.readSecret(account: "b")
        XCTAssertEqual(spy.reads, 2, "accounts are remembered separately")
    }

    func testARefusalStandsUntilTheUserAsksAgain() throws {
        for refusal in [errSecUserCanceled, errSecAuthFailed] {
            let spy = SpyBackend(status: refusal)
            let keychain = service(spy)

            for _ in 0..<3 {
                XCTAssertThrowsError(try keychain.readSecret(account: "a")) {
                    XCTAssertEqual($0 as? KeychainError, .unhandledStatus(refusal))
                }
            }
            XCTAssertEqual(spy.reads, 1, "saying no once must be enough")

            spy.answer(secret: "saved-key")
            keychain.forgetRefusedRead(account: "a")
            XCTAssertEqual(try keychain.readSecret(account: "a"), "saved-key")
        }
    }

    func testAskingAgainForOneKeyLeavesTheOthersRefused() throws {
        let spy = SpyBackend(status: errSecUserCanceled)
        let keychain = service(spy)
        XCTAssertThrowsError(try keychain.readSecret(account: "a"))
        XCTAssertThrowsError(try keychain.readSecret(account: "b"))

        spy.answer(secret: "saved-key")
        keychain.forgetRefusedRead(account: "a")
        XCTAssertEqual(try keychain.readSecret(account: "a"), "saved-key")
        XCTAssertThrowsError(try keychain.readSecret(account: "b"))
        XCTAssertEqual(spy.reads, 3)
    }

    /// A locked keychain unlocks and an unsaved key gets saved. Neither is an answer from the user.
    func testPassingStatesAreNotRemembered() throws {
        let locked = SpyBackend(status: errSecInteractionNotAllowed)
        let lockedKeychain = service(locked)
        XCTAssertThrowsError(try lockedKeychain.readSecret(account: "a"))
        locked.answer(secret: "saved-key")
        XCTAssertEqual(try lockedKeychain.readSecret(account: "a"), "saved-key")

        let empty = SpyBackend(secret: nil)
        let emptyKeychain = service(empty)
        XCTAssertNil(try emptyKeychain.readSecret(account: "a"))
        empty.answer(secret: "saved-key")
        XCTAssertEqual(try emptyKeychain.readSecret(account: "a"), "saved-key")
    }

    // MARK: - Never answering with an old secret

    func testSavingAndDeletingReplaceWhatWasRemembered() throws {
        let keychain = service(SpyBackend())
        XCTAssertEqual(try keychain.readSecret(account: "a"), "saved-key")

        try keychain.saveSecret("new-key", account: "a")
        XCTAssertEqual(try keychain.readSecret(account: "a"), "new-key")

        try keychain.deleteSecret(account: "a")
        XCTAssertNil(try keychain.readSecret(account: "a"))
    }

    /// The prompt can stay up for minutes. A key replaced meanwhile must win over the one the
    /// prompt finally releases.
    func testAReadThatFinishesAfterASaveIsNotRemembered() throws {
        let spy = SpyBackend(secret: "old-key")
        let keychain = service(spy)
        spy.duringNextRead { try? keychain.saveSecret("new-key", account: "a") }

        _ = try keychain.readSecret(account: "a")
        XCTAssertEqual(try keychain.readSecret(account: "a"), "new-key")
    }

    /// Removed in Keychain Access, which TokenPilot is not told about.
    func testAnItemFoundMissingIsForgotten() throws {
        let spy = SpyBackend()
        let keychain = service(spy)
        XCTAssertEqual(try keychain.readSecret(account: "a"), "saved-key")

        spy.answer(secret: nil)
        XCTAssertFalse(try keychain.containsSecret(account: "a"))
        XCTAssertNil(try keychain.readSecret(account: "a"))
    }

    // MARK: - Not reading at all

    func testCheckingForAKeyDoesNotReadIt() throws {
        let spy = SpyBackend()
        XCTAssertTrue(try service(spy).containsSecret(account: "a"))
        XCTAssertEqual(spy.reads, 0)
    }

    /// Settings only shows whether each secret exists, and read all six to find out.
    func testSettingsAndConnectionChecksOnlyLookForTheKey() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let model = try String(
            contentsOf: root.appendingPathComponent("Sources/TokenApp/ViewModels/TokenPilotViewModel.swift"),
            encoding: .utf8
        )
        let presence = try XCTUnwrap(model.range(of: "func refreshStoredCredentialPresence()"))
        let presenceEnd = try XCTUnwrap(model.range(of: "\n    }\n", range: presence.upperBound..<model.endIndex))
        let body = model[presence.upperBound..<presenceEnd.lowerBound]
        XCTAssertTrue(body.contains("containsSecret"))
        XCTAssertFalse(body.contains("readSecret"))

        let connection = try String(
            contentsOf: root.appendingPathComponent("Sources/TokenCore/Services/DataSourceConnectionService.swift"),
            encoding: .utf8
        )
        XCTAssertFalse(connection.contains("readSecret"))

        let check = try XCTUnwrap(model.range(of: "func checkConnection(_ provider: Provider) async {"))
        let checkEnd = try XCTUnwrap(model.range(of: "\n    }\n", range: check.upperBound..<model.endIndex))
        XCTAssertTrue(
            model[check.upperBound..<checkEnd.lowerBound].contains("keychain.forgetRefusedRead(account: Self.apiKeyAccount(for: provider))"),
            "after a refusal, Check is the only way to be asked again"
        )
        XCTAssertEqual(
            model.components(separatedBy: "if preferringInput { keychain.forgetRefusedRead(account: ").count - 1, 2,
            "Test asks again for Telegram and Discord; automatic alerts must not"
        )
    }

    // MARK: - Saying what happened

    func testAdaptersReportAnUnreadableKeyInsteadOfAskingForOne() async {
        var settings = AppSettings()
        let refused = service(SpyBackend(status: errSecUserCanceled))
        let http = UnreachableHTTP()
        let adapters: [any ProviderRefreshAdapter] = [
            DeepSeekBalanceAdapter(httpClient: http, keychain: refused),
            MiniMaxTokenPlanAdapter(httpClient: http, keychain: refused),
            ZAIUsageAdapter(httpClient: http, keychain: refused),
            OpenRouterAdapter(httpClient: http, keychain: refused)
        ]

        for adapter in adapters {
            _ = settings.setProviderEnabled(adapter.provider, isEnabled: true)
            let result = await adapter.refresh(settings: settings, now: Date())
            XCTAssertEqual(result.typedErrors.map(\.code), ["keychainReadFailed"], "\(adapter.provider)")
            XCTAssertNotEqual(result.snapshot.statusMessage, "API key required", "\(adapter.provider) has a saved key")
        }
    }

    /// The connection check finds the key without reading it, so on its own it answered "Connected"
    /// for a provider whose every refresh was failing.
    func testAnUnreadableKeyIsNotAConnection() async {
        var settings = AppSettings()
        _ = settings.setProviderEnabled(.minimax, isEnabled: true)
        let refused = MiniMaxTokenPlanAdapter(httpClient: UnreachableHTTP(), keychain: service(SpyBackend(status: errSecUserCanceled)))
        let errors = await refused.refresh(settings: settings, now: Date()).typedErrors
        let saved = ProviderDataSource(provider: .minimax, status: .connected, confidence: .medium, statusMessage: "API key saved in Keychain")

        let shown = saved.reflecting(errors)
        XCTAssertEqual(shown.status, .permissionDenied)
        XCTAssertEqual(shown.statusMessage, "API key could not be read")
        XCTAssertEqual(shown.connectionDiagnostic().nextAction, .refreshWhenStale, "there is no folder to grant")
        XCTAssertTrue(shown.connectionDiagnostic().redactedDetail.contains("Keychain"), "macOS refused a key, not a file")
        for provider in [Provider.minimax, .zai, .openrouter] {
            let unset = ProviderDataSource(provider: provider, status: .manual).connectionDiagnostic()
            XCTAssertEqual(unset.nextAction, .enterAPIKey, "\(provider) has no status to paste")
            XCTAssertFalse(unset.redactedDetail.contains("Codex"), "\(provider)")
        }

        XCTAssertEqual(saved.reflecting([]), saved)
        let another = ProviderDataSource(provider: .zai, status: .connected)
        XCTAssertEqual(another.reflecting(errors), another, "one refused key says nothing about the others")
        let removed = ProviderDataSource(provider: .minimax, status: .manual, statusMessage: "API key required")
        XCTAssertEqual(removed.reflecting(errors), removed, "a deleted key is missing, not unreadable")
    }

    func testDeepSeekKeepsItsManualBalanceWhenTheKeyIsUnreadable() async {
        var settings = AppSettings()
        settings.deepSeekBalance.manualFallbackEnabled = true
        settings.deepSeekBalance.manualBalanceText = "12.5"
        let adapter = DeepSeekBalanceAdapter(
            httpClient: UnreachableHTTP(),
            keychain: service(SpyBackend(status: errSecUserCanceled))
        )

        let result = await adapter.refresh(settings: settings, now: Date())
        XCTAssertNotNil(result.snapshot.balance)
        XCTAssertEqual(result.typedErrors.map(\.code), ["keychainReadFailed"])
    }

    func testTheMessagesAreTranslated() {
        for key in ["API key could not be read", "The saved API key could not be read from Keychain. Check the connection to try again."] {
            for language in [TokenPilotLanguage.ko, .ja, .zhHans, .zhHant] {
                XCTAssertNotEqual(TokenPilotLocalizer.localized(key, language: language), key, "\(language)")
            }
        }
    }
}
