import Foundation

/// Persisted review eligibility counters stored in `UserDefaults` via `setIfChanged`.
public struct AppReviewPromptState: Codable, Equatable, Sendable {
    public var firstSeenAt: Date?
    public var successfulConnectedRefreshes: Int
    public var lastPromptedAt: Date?
    public var lastPromptedVersion: String?

    public init(
        firstSeenAt: Date? = nil,
        successfulConnectedRefreshes: Int = 0,
        lastPromptedAt: Date? = nil,
        lastPromptedVersion: String? = nil
    ) {
        self.firstSeenAt = firstSeenAt
        self.successfulConnectedRefreshes = max(successfulConnectedRefreshes, 0)
        self.lastPromptedAt = lastPromptedAt
        self.lastPromptedVersion = lastPromptedVersion
    }
}

/// Evaluates whether the user has had enough healthy, non-sample sessions to ask
/// quietly for an App Store review using `StoreKit`'s system prompt.
public final class AppReviewPromptService {
    public static let minimumDaysSinceFirstSeen: TimeInterval = 7 * 24 * 60 * 60
    public static let minimumSuccessfulRefreshes: Int = 5
    public static let cooldownInterval: TimeInterval = 120 * 24 * 60 * 60

    private let userDefaults: UserDefaults
    private let storageKey: String

    public init(
        userDefaults: UserDefaults = .standard,
        storageKey: String = "tokenpilot.reviewPromptState.v1"
    ) {
        self.userDefaults = userDefaults
        self.storageKey = storageKey
    }

    public func loadState() -> AppReviewPromptState {
        guard let data = userDefaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(AppReviewPromptState.self, from: data) else {
            return AppReviewPromptState()
        }
        return decoded
    }

    public func recordAppLaunch(now: Date = Date()) {
        var state = loadState()
        guard state.firstSeenAt == nil else { return }
        state.firstSeenAt = now
        saveState(state)
    }

    public func recordRefreshOutcome(
        hasConnectedData: Bool,
        isSampleMode: Bool,
        hasErrors: Bool,
        now: Date = Date()
    ) {
        var state = loadState()
        if state.firstSeenAt == nil {
            state.firstSeenAt = now
        }
        if hasConnectedData && !isSampleMode && !hasErrors {
            state.successfulConnectedRefreshes += 1
        }
        saveState(state)
    }

    public func shouldRequestReview(
        appVersion: String,
        hasConnectedData: Bool,
        isSampleMode: Bool,
        hasErrors: Bool,
        now: Date = Date()
    ) -> Bool {
        guard hasConnectedData, !isSampleMode, !hasErrors else { return false }
        let normalizedVersion = appVersion.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedVersion.isEmpty else { return false }

        let state = loadState()
        guard let firstSeenAt = state.firstSeenAt,
              now.timeIntervalSince(firstSeenAt) >= Self.minimumDaysSinceFirstSeen else {
            return false
        }
        guard state.successfulConnectedRefreshes >= Self.minimumSuccessfulRefreshes else {
            return false
        }
        if state.lastPromptedVersion == normalizedVersion {
            return false
        }
        if let lastPromptedAt = state.lastPromptedAt,
           now.timeIntervalSince(lastPromptedAt) < Self.cooldownInterval {
            return false
        }
        return true
    }

    public func markPrompted(appVersion: String, now: Date = Date()) {
        var state = loadState()
        let normalizedVersion = appVersion.trimmingCharacters(in: .whitespacesAndNewlines)
        state.lastPromptedAt = now
        if !normalizedVersion.isEmpty {
            state.lastPromptedVersion = normalizedVersion
        }
        saveState(state)
    }

    private func saveState(_ state: AppReviewPromptState) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        userDefaults.setIfChanged(data, forKey: storageKey)
    }
}
