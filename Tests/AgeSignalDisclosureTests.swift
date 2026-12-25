import XCTest
@testable import TokenCore

/// The App Store build reads two things the other build does not, and has to say so.
final class AgeSignalDisclosureTests: XCTestCase {
    func testThePrivacyPageNamesWhatTheAppStoreBuildReads() {
        for (language, ageRange, country, version) in [
            (TokenPilotLanguage.ko, "연령대", "App Store 계정 국가", "27.3"),
            (.en, "age range", "App Store account’s country", "27.3"),
            (.ja, "年齢の範囲", "App Store アカウントの国", "27.3"),
            (.zhHans, "年龄段", "App Store 账户所在国家", "27.3"),
            (.zhHant, "年齡層", "App Store 帳號所在的國家", "27.3")
        ] {
            let text = LedgerL10n.text("privacy.ageRangeSandboxed", language)
            for word in [ageRange, country, version, "Apple"] { XCTAssertTrue(text.contains(word), "\(language): \(word)") }
        }
    }

    /// The system's age check has a network error of its own, so the page cannot say nothing goes out.
    func testTheSandboxedNetworkClaimCoversOnlyWhatTheAppSends() {
        for (language, own) in [
            (TokenPilotLanguage.ko, "TokenPilot이 직접"), (.en, "TokenPilot itself"), (.ja, "TokenPilot 自身"),
            (.zhHans, "TokenPilot 本身"), (.zhHant, "TokenPilot 本身")
        ] {
            let text = LedgerL10n.text("privacy.networkSandboxed", language)
            XCTAssertTrue(text.contains(own) && text.contains("Apple"), "\(language)")
        }
    }
}
