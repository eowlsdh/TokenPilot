import XCTest
@testable import TokenCore

/// California AB 1043: how the system's answer is read, and when it is asked for.
final class AgeSignalTests: XCTestCase {
    func testTheFourBracketsFromTheRequestedGates() {
        XCTAssertEqual(AgeSignal.gates.0, 13)
        XCTAssertEqual(AgeSignal.gates.1, 16)
        XCTAssertEqual(AgeSignal.gates.2, 18)

        XCTAssertEqual(AgeSignal.shared(lowerBound: nil, upperBound: 12), .under13)
        XCTAssertEqual(AgeSignal.shared(lowerBound: 0, upperBound: 12), .under13)
        XCTAssertEqual(AgeSignal.shared(lowerBound: 13, upperBound: 15), .age13to15)
        XCTAssertEqual(AgeSignal.shared(lowerBound: 16, upperBound: 17), .age16to17)
        XCTAssertEqual(AgeSignal.shared(lowerBound: 18, upperBound: nil), .adult)
    }

    /// Apple's reference reads `upperBound` as the gate; its sandbox table as the age before it.
    func testTheGateWrittenAsTheUpperBoundIsTheSameBracket() {
        XCTAssertEqual(AgeSignal.shared(lowerBound: nil, upperBound: 13), .under13)
        XCTAssertEqual(AgeSignal.shared(lowerBound: 13, upperBound: 16), .age13to15)
        XCTAssertEqual(AgeSignal.shared(lowerBound: 16, upperBound: 18), .age16to17)
        XCTAssertEqual(AgeSignal.shared(lowerBound: nil, upperBound: 18), .minorUnspecified)
        XCTAssertEqual(AgeSignal.shared(lowerBound: 13, upperBound: 18), .minorUnspecified)
        XCTAssertEqual(AgeSignal.shared(lowerBound: nil, upperBound: 19), .unavailable)
    }

    func testAnotherRegionsGatesStillNeverGuess() {
        XCTAssertEqual(AgeSignal.shared(lowerBound: 21, upperBound: nil), .adult)
        XCTAssertEqual(AgeSignal.shared(lowerBound: nil, upperBound: 17), .minorUnspecified)
        XCTAssertEqual(AgeSignal.shared(lowerBound: 13, upperBound: 17), .minorUnspecified)
        XCTAssertEqual(AgeSignal.shared(lowerBound: 12, upperBound: 15), .minorUnspecified)
        // Could be 13 or 30.
        XCTAssertEqual(AgeSignal.shared(lowerBound: 13, upperBound: nil), .unavailable)
        XCTAssertEqual(AgeSignal.shared(lowerBound: 16, upperBound: 20), .unavailable)
    }

    func testARangeThatSaysNothingIsNotAnAdult() {
        XCTAssertEqual(AgeSignal.shared(lowerBound: nil, upperBound: nil), .unavailable)
        XCTAssertEqual(AgeSignal.shared(lowerBound: 18, upperBound: 12), .unavailable)
        XCTAssertEqual(AgeSignal.shared(lowerBound: nil, upperBound: -1), .unavailable)
    }

    func testOnlyALowerBoundOfEighteenIsEverAnAdult() {
        let bounds: [Int?] = [nil, -1, 0, 12, 13, 15, 16, 17, 18, 21]
        for lower in bounds {
            for upper in bounds where AgeSignal.shared(lowerBound: lower, upperBound: upper) == .adult {
                XCTAssertGreaterThanOrEqual(lower ?? 0, 18, "upper: \(String(describing: upper))")
            }
        }
    }

    func testAUnitedStatesAccountIsAsked() {
        XCTAssertEqual(AgeSignalRequirement.resolve(storefrontCountry: "USA"), .required)
    }

    func testAnAccountOutsideTheUnitedStatesIsNotAsked() {
        for country in ["KOR", "JPN", "GBR", "CAN"] {
            XCTAssertEqual(AgeSignalRequirement.resolve(storefrontCountry: country), .notRequired, country)
        }
    }

    func testAnUnknownAccountCountryIsNotANo() {
        XCTAssertEqual(AgeSignalRequirement.resolve(storefrontCountry: nil), .unknown)
        XCTAssertEqual(AgeSignalRequirement.resolve(storefrontCountry: ""), .unknown)
    }

    @MainActor
    func testNoWindowShowsOutsideTheUnitedStatesOrWithoutACountry() async {
        for country in ["KOR", "", nil] as [String?] {
            let source = FakeAgeSignalSource(requirement: .resolve(storefrontCountry: country), signal: .adult)
            let defaults = makeTestDefaults("AgeSignalCountry")
            _ = await AgeSignalCheck(defaults: defaults).run(source)

            XCTAssertEqual(source.requests, 0, String(describing: country))
            // Nothing is saved, so the next launch checks the country again.
            XCTAssertTrue(defaults.dictionaryRepresentation().isEmpty, String(describing: country))
        }
    }

    @MainActor
    func testTheSheetIsOnlyShownWhenRequired() async {
        for (requirement, expected) in [(AgeSignalRequirement.notRequired, AgeSignal.notRequired), (.unknown, .unavailable)] {
            let source = FakeAgeSignalSource(requirement: requirement, signal: .adult)
            let defaults = makeTestDefaults("AgeSignalNotAsked")
            let signal = await AgeSignalCheck(defaults: defaults).run(source)

            XCTAssertEqual(signal, expected)
            XCTAssertEqual(source.requests, 0)
            // A person can move into a region that asks, so the next launch checks again.
            XCTAssertTrue(defaults.dictionaryRepresentation().isEmpty)
        }
    }

    @MainActor
    func testTheAnswerIsPassedOnWhenRequired() async {
        for expected in [AgeSignal.under13, .declined, .unavailable] {
            let source = FakeAgeSignalSource(requirement: .required, signal: expected)
            let signal = await AgeSignalCheck(defaults: makeTestDefaults("AgeSignalAsked")).run(source)

            XCTAssertEqual(signal, expected)
            XCTAssertEqual(source.requests, 1)
        }
    }

    @MainActor
    func testAnAnsweredRequestIsNotRepeatedOnTheNextLaunch() async {
        let defaults = makeTestDefaults("AgeSignalAnswered")
        let source = FakeAgeSignalSource(requirement: .required, signal: .under13)

        _ = await AgeSignalCheck(defaults: defaults).run(source)
        let nextLaunch = await AgeSignalCheck(defaults: defaults).run(source)

        XCTAssertNil(nextLaunch)
        XCTAssertEqual(source.questions, 1)
        XCTAssertEqual(source.requests, 1)
        // Only that it was answered: not the bracket, under any key.
        let stored = defaults.dictionaryRepresentation()
        XCTAssertEqual(Array(stored.keys), [AgeSignalCheck.answeredKey])
        XCTAssertEqual(stored[AgeSignalCheck.answeredKey] as? Bool, true)
    }

    @MainActor
    func testAFailedRequestIsTriedAgainADayLater() async {
        let defaults = makeTestDefaults("AgeSignalFailed")
        let source = FakeAgeSignalSource(requirement: .required, signal: nil)
        let start = Date(timeIntervalSince1970: 1_800_000_000)

        let first = await AgeSignalCheck(defaults: defaults, now: { start }).run(source)
        let nextDay = await AgeSignalCheck(defaults: defaults, now: { start.addingTimeInterval(86_400) }).run(source)

        XCTAssertEqual(first, .unavailable)
        XCTAssertEqual(nextDay, .unavailable)
        XCTAssertEqual(source.requests, 2)
        // A failure is not an answer: only the time of the attempt is kept.
        XCTAssertEqual(Array(defaults.dictionaryRepresentation().keys), [AgeSignalCheck.attemptedKey])
    }

    @MainActor
    func testItAsksOncePerProcess() async {
        let source = FakeAgeSignalSource(requirement: .required, signal: .age16to17)
        let check = AgeSignalCheck(defaults: makeTestDefaults("AgeSignalOnce"))

        async let first = check.run(source)
        async let second = check.run(source)
        let together = await [first, second]
        let later = await check.run(source)

        XCTAssertEqual(together, [.age16to17, .age16to17])
        XCTAssertEqual(later, .age16to17)
        XCTAssertEqual(source.questions, 1)
        XCTAssertEqual(source.requests, 1)
    }

    func testOnlyTheAppStoreBuildCarriesTheEntitlement() throws {
        let resources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Resources")
        let key = "com.apple.developer.declared-age-range"

        func entitlements(_ name: String) throws -> [String: Any] {
            let data = try Data(contentsOf: resources.appendingPathComponent(name))
            return try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
        }

        XCTAssertEqual(try entitlements("TokenPilot-AppStore.entitlements")[key] as? Bool, true)
        // A restricted entitlement without a provisioning profile stops an app from launching.
        XCTAssertNil(try entitlements("TokenPilot.entitlements")[key])
    }
}

@MainActor
private final class FakeAgeSignalSource: AgeSignalSource {
    private let stubbedRequirement: AgeSignalRequirement
    private let signal: AgeSignal?
    private(set) var questions = 0
    private(set) var requests = 0

    init(requirement: AgeSignalRequirement, signal: AgeSignal?) {
        stubbedRequirement = requirement
        self.signal = signal
    }

    func requirement() async -> AgeSignalRequirement {
        questions += 1
        await Task.yield()
        return stubbedRequirement
    }

    func requestSignal() async -> AgeSignal? {
        requests += 1
        return signal
    }
}
