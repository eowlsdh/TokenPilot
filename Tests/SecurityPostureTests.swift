import XCTest

final class SecurityPostureTests: XCTestCase {
    /// The config keeps gitleaks' default rules, adds one for provider OAuth structures, and only
    /// allows placeholders when the placeholder is most of the value. An unbounded fragment
    /// allowance let a real 68-character token through because it happened to contain "QwErTy".
    func testGitleaksConfigKeepsDefaultRulesAndOnlyAllowsBoundedPlaceholders() throws {
        let config = try String(contentsOf: Self.projectRootURL().appendingPathComponent(".gitleaks.toml"))

        XCTAssertTrue(config.contains("useDefault = true"))
        XCTAssertTrue(config.contains("id = \"tokenpilot-provider-oauth\""), "the provider OAuth rule is gone")
        XCTAssertTrue(config.contains("secret-group = 1"))
        XCTAssertFalse(config.contains(".*"), "an unbounded wildcard would allow anything around a placeholder")
        XCTAssertTrue(config.contains("{0,20}"), "placeholder allowances must stay length-bounded")
        XCTAssertFalse(config.contains("'''(?i)^Tests/"), "tests are scanned too: a real token pasted into a fixture must be caught")
    }

    /// Secrets are scanned before anything is built, and the ignore check runs the script that
    /// exists — the path is case-sensitive on the Linux runner, and `scripts/` would not be found.
    func testCISecretScanGatesTheBuildAndRunsTheRealIgnoreCheck() throws {
        let root = Self.projectRootURL()
        let ci = try String(contentsOf: root.appendingPathComponent(".github/workflows/ci.yml"))
        let preCommit = try String(contentsOf: root.appendingPathComponent(".pre-commit-config.yaml"))

        XCTAssertTrue(ci.contains("secret-scan:"))
        XCTAssertTrue(ci.contains("needs: secret-scan"), "the build must wait for the secret scan")
        XCTAssertTrue(ci.contains("fetch-depth: 0"), "a shallow clone cannot scan history")
        for text in [ci, preCommit] {
            XCTAssertTrue(text.contains("Scripts/check-gitignore.sh"))
            XCTAssertFalse(text.contains(" scripts/check-gitignore.sh"), "lower-case path does not exist on a case-sensitive runner")
        }
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: root.appendingPathComponent("Scripts/check-gitignore.sh").path))
    }

    /// A manual run used to build the branch it was started from and publish that under the tag it was given.
    func testReleaseWorkflowBuildsTheTagItPublishes() throws {
        let release = try String(contentsOf: Self.projectRootURL().appendingPathComponent(".github/workflows/release.yml"))
        let checkouts = release.components(separatedBy: "uses: actions/checkout@").dropFirst()
            .map { $0.components(separatedBy: "\n\n")[0] }

        XCTAssertEqual(checkouts.count, 2)
        // An empty ref is the pushed commit. The second job builds what the first one scanned.
        XCTAssertTrue(checkouts.first?.contains("ref: ${{ inputs.tag && format('refs/tags/{0}', inputs.tag) || '' }}") == true)
        XCTAssertTrue(checkouts.last?.contains("ref: ${{ needs.secret-scan.outputs.commit }}") == true)
        XCTAssertTrue(release.contains("commit: ${{ steps.commit.outputs.sha }}"))
    }

    /// `URLCredential(trust:)` accepts whatever certificate the server showed. Some of these requests carry a sign-in.
    func testNoCodeAcceptsACertificateTheSystemHasNotChecked() throws {
        let sources = Self.projectRootURL().appendingPathComponent("Sources")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }

        XCTAssertGreaterThan(files.count, 50)
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            XCTAssertFalse(text.contains("URLCredential(trust"), file.lastPathComponent)
        }
    }

    func testAppStoreEntitlementsEnableSandboxWithoutChangingDefaultProfile() throws {
        let root = Self.projectRootURL()
        let defaultEntitlements = try Self.plistDictionary(at: root.appendingPathComponent("Resources/TokenPilot.entitlements"))
        let appStoreEntitlements = try Self.plistDictionary(at: root.appendingPathComponent("Resources/TokenPilot-AppStore.entitlements"))

        XCTAssertNil(defaultEntitlements["com.apple.security.app-sandbox"])
        XCTAssertEqual(appStoreEntitlements["com.apple.security.app-sandbox"] as? Bool, true)
        XCTAssertEqual(appStoreEntitlements["com.apple.security.files.user-selected.read-only"] as? Bool, true)
        XCTAssertEqual(appStoreEntitlements["com.apple.security.network.client"] as? Bool, true)
    }

    func testSecurityDocsTreatTelegramRequestURLsAsSecretBearing() throws {
        let root = Self.projectRootURL()
        let security = try String(contentsOf: root.appendingPathComponent("SECURITY.md"))
        let privacy = try String(contentsOf: root.appendingPathComponent("docs/PRIVACY.md"))

        XCTAssertTrue(security.contains("Telegram Bot API endpoints include the bot token in the URL path"))
        XCTAssertTrue(security.contains("must not log, export, persist, proxy-debug, or surface full Telegram request URLs"))
        XCTAssertTrue(privacy.contains("Telegram's Bot API places the bot token in the request URL path"))
        XCTAssertTrue(privacy.contains("never be logged, exported, proxied for debugging, or shown"))
    }

    func testGrokLocalSignalsDocsStayTruthfulAndCredentialFree() throws {
        let root = Self.projectRootURL()
        let documentationPaths = [
            "README.md",
            "README.ko.md",
            "README.ja.md",
            "README.zh-CN.md",
            "SETTINGS_GUIDE.md",
            "SECURITY.md",
            "docs/PRIVACY.md"
        ]
        let forbiddenClaims = [
            "https://api.x.ai",
            "http://api.x.ai",
            "api.x.ai",
            "console.x.ai",
            "x.ai/api",
            "/v1/usage",
            "/v1/billing",
            "/v1/teams",
            "supports live xAI billing",
            "supports Grok web subscription",
            "validates xAI credentials"
        ]

        for path in documentationPaths {
            let document = try String(contentsOf: root.appendingPathComponent(path))
            for claim in forbiddenClaims {
                XCTAssertFalse(document.localizedCaseInsensitiveContains(claim), "\(path) should not claim a live xAI endpoint or capability: \(claim)")
            }
            XCTAssertTrue(document.localizedCaseInsensitiveContains("signals.json"), "\(path) should document the bounded Grok local-signals source.")
            XCTAssertTrue(document.localizedCaseInsensitiveContains("auth.json"), "\(path) should state that Grok authentication files are excluded.")
        }

        for path in ["README.md", "README.ko.md", "README.ja.md", "README.zh-CN.md"] {
            let readme = try String(contentsOf: root.appendingPathComponent(path))
            XCTAssertTrue(readme.localizedCaseInsensitiveContains("grok"), "\(path) should document Grok local context.")
            XCTAssertTrue(readme.localizedCaseInsensitiveContains("xai"), "\(path) should identify the xAI provider.")
            XCTAssertTrue(readme.localizedCaseInsensitiveContains("oauth"), "\(path) should state that OAuth tokens are excluded.")
            XCTAssertTrue(readme.localizedCaseInsensitiveContains("contextWindowUsage"), "\(path) should identify the numeric local-context basis.")
            XCTAssertFalse(readme.localizedCaseInsensitiveContains("live xAI billing is supported"))
            XCTAssertFalse(readme.localizedCaseInsensitiveContains("Grok web subscription tracking is supported"))
        }

        let settings = try String(contentsOf: root.appendingPathComponent("SETTINGS_GUIDE.md"))
        let security = try String(contentsOf: root.appendingPathComponent("SECURITY.md"))
        let privacy = try String(contentsOf: root.appendingPathComponent("docs/PRIVACY.md"))

        XCTAssertTrue(settings.contains("파일명은 정확히 `signals.json`이어야 합니다"))
        XCTAssertTrue(settings.contains("symlink는 거부합니다"))
        XCTAssertTrue(settings.contains("최대 256 KiB"))
        XCTAssertTrue(security.contains("it does not ingest prompts, responses, credentials, or other session content"))
        XCTAssertTrue(security.contains("not provider quota, subscription quota, or API billing data"))
        XCTAssertTrue(privacy.contains("rejects symlinks"))
        XCTAssertTrue(privacy.contains("parses only numeric context fields"))
    }

    func testGitignoreRejectsXAILocalCredentialsAndResponses() throws {
        let ignore = try String(contentsOf: Self.projectRootURL().appendingPathComponent(".gitignore"))

        XCTAssertTrue(ignore.contains("xai-api-key*"))
        XCTAssertTrue(ignore.contains("xai-management-key*"))
        XCTAssertTrue(ignore.contains("xai-response*.json"))
    }

    private static func projectRootURL() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private static func plistDictionary(at url: URL) throws -> [String: Any] {
        let data = try Data(contentsOf: url)
        let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        return try XCTUnwrap(plist as? [String: Any])
    }
}
