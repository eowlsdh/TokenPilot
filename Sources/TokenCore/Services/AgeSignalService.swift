import Foundation

/// The age signal California's AB 1043 has an app ask its app store for.
///
/// Only a bracket, never a birth date. It lives in memory for the life of the process and is never
/// saved, logged, exported or sent anywhere. No screen or feature reads it yet.
///
/// Only the four bracket cases and `minorUnspecified` say anything about age. Every other case
/// means "not known", and must never be read as adult.
public enum AgeSignal: Equatable, Sendable {
    case under13
    case age13to15
    case age16to17
    case adult
    /// Under 18, in a range that does not fit one bracket. Some regions use their own age gates.
    case minorUnspecified
    /// The person, or their parent, did not share a range.
    case declined
    /// The App Store account is not in the United States, so no range is asked for.
    case notRequired
    /// No answer: an older macOS, a build from outside the App Store, an error, or a range that says nothing.
    case unavailable

    /// The age gates to ask for. They split the four brackets the law names.
    public static let gates = (13, 16, 18)

    /// Reads a shared range; either bound can be absent.
    ///
    /// Apple's sandbox table gives the last age of a bracket as `upperBound` (12, 15, 17), while the
    /// reference reads like the gate itself (13, 16, 18). Both are accepted.
    public static func shared(lowerBound: Int?, upperBound: Int?) -> AgeSignal {
        if let lowerBound, let upperBound, lowerBound > upperBound { return .unavailable }
        let lower = lowerBound ?? 0

        if lower >= 18 { return .adult }
        guard let upperBound, upperBound >= 0 else { return .unavailable }
        if lower < 13, upperBound <= 13 { return .under13 }
        if (13..<16).contains(lower), upperBound <= 16 { return .age13to15 }
        if lower >= 16, upperBound <= 18 { return .age16to17 }
        return upperBound <= 18 ? .minorUnspecified : .unavailable
    }
}

/// Whether this person's age range has to be asked for.
public enum AgeSignalRequirement: Equatable, Sendable {
    case required
    case notRequired
    case unknown

    /// Only an App Store account in the United States is asked. The country is the one thing that
    /// decides: what the system says about eligibility or regulation is not consulted.
    ///
    /// Nil or empty means the country is not known, which is not a no.
    public static func resolve(storefrontCountry: String?) -> AgeSignalRequirement {
        guard let storefrontCountry, !storefrontCountry.isEmpty else { return .unknown }
        return storefrontCountry == "USA" ? .required : .notRequired
    }
}

/// What the system can be asked. The app implements it with `DeclaredAgeRange` and StoreKit.
@MainActor
public protocol AgeSignalSource {
    func requirement() async -> AgeSignalRequirement
    /// Shows the system's sharing sheet if the system decides one is needed.
    /// Nil when the request failed, so the system never answered.
    func requestSignal() async -> AgeSignal?
}

/// Asks only when the question applies, at most once per process, not again after an answer, and
/// after a failure not again for a day.
///
/// Asking means putting a window in front of whatever the person is doing, so an answered request
/// is remembered as a yes or no. The bracket itself is not, which leaves later launches with none.
@MainActor
public final class AgeSignalCheck {
    static let answeredKey = "tokenPilot.ageRangeRequestAnswered"
    /// When an unanswered request was last made. Removed once there is an answer.
    static let attemptedKey = "tokenPilot.ageRangeRequestAttemptedAt"
    static let retryInterval: TimeInterval = 24 * 60 * 60

    private let defaults: UserDefaults
    private let now: () -> Date
    private var task: Task<AgeSignal?, Never>?

    public init(defaults: UserDefaults = .standard, now: @escaping () -> Date = { Date() }) {
        self.defaults = defaults
        self.now = now
    }

    /// Nil when an earlier launch already got an answer, so this one did not ask.
    public func run(_ source: any AgeSignalSource) async -> AgeSignal? {
        if let task { return await task.value }
        let defaults = defaults
        let now = now
        let task = Task { @MainActor () -> AgeSignal? in
            guard !defaults.bool(forKey: Self.answeredKey) else { return nil }
            switch await source.requirement() {
            case .required:
                // A time in the future means the clock was moved back; it must not block forever.
                if let last = defaults.object(forKey: Self.attemptedKey) as? Date,
                   (0..<Self.retryInterval).contains(now().timeIntervalSince(last)) {
                    return .unavailable
                }
                // Saved before the window shows, so quitting while it is up counts as an attempt.
                defaults.set(now(), forKey: Self.attemptedKey)
                guard let answer = await source.requestSignal() else { return .unavailable }
                defaults.set(true, forKey: Self.answeredKey)
                defaults.removeObject(forKey: Self.attemptedKey)
                return answer
            case .notRequired: return .notRequired
            case .unknown: return .unavailable
            }
        }
        self.task = task
        return await task.value
    }
}
