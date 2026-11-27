import Foundation

/// Suggestion highlighting an alternative AI coding provider with healthy remaining headroom
/// when the user's primary provider is running low on quota.
public struct SmartPilotRecommendation: Equatable, Sendable {
    public let recommendedProvider: Provider
    public let remainingPercent: Int
    public let sourceProvider: Provider

    public init(recommendedProvider: Provider, remainingPercent: Int, sourceProvider: Provider) {
        self.recommendedProvider = recommendedProvider
        self.remainingPercent = min(max(remainingPercent, 0), 100)
        self.sourceProvider = sourceProvider
    }
}

/// Evaluates trusted capacity assessments to surface which alternative tool has the most
/// remaining headroom right now. Never synthesizes quota from activity-only or stale sources.
public enum SmartPilotRecommendationService {
    public static let minimumRecommendedRemainingPercent = 50
    public static let pressureRemainingThresholdPercent = 25

    public static func recommend(
        from assessments: [CapacityAssessment],
        primaryAssessment: CapacityAssessment?
    ) -> SmartPilotRecommendation? {
        guard let primaryAssessment else { return nil }
        guard isUnderPressure(primaryAssessment) else { return nil }

        let primaryProvider = primaryAssessment.observation.seriesID.provider
        var bestByProvider: [Provider: Int] = [:]

        for assessment in assessments {
            let candidateProvider = assessment.observation.seriesID.provider
            guard candidateProvider != primaryProvider else { continue }
            guard assessment.freshness == .fresh else { continue }
            let authority = assessment.observation.authority
            guard authority == .providerReported || authority == .localDerived else { continue }
            guard let used = assessment.observation.value.usedPercent else { continue }

            let remaining = max(0, min(100, 100 - used))
            guard remaining >= minimumRecommendedRemainingPercent else { continue }

            if let existing = bestByProvider[candidateProvider] {
                bestByProvider[candidateProvider] = min(existing, remaining)
            } else {
                bestByProvider[candidateProvider] = remaining
            }
        }

        guard let best = bestByProvider.max(by: { lhs, rhs in
            if lhs.value != rhs.value { return lhs.value < rhs.value }
            return lhs.key.rawValue > rhs.key.rawValue
        }) else {
            return nil
        }

        return SmartPilotRecommendation(
            recommendedProvider: best.key,
            remainingPercent: best.value,
            sourceProvider: primaryProvider
        )
    }

    private static func isUnderPressure(_ assessment: CapacityAssessment) -> Bool {
        if assessment.risk == .warning || assessment.risk == .critical {
            return true
        }
        if let used = assessment.observation.value.usedPercent {
            let remaining = max(0, min(100, 100 - used))
            return remaining <= pressureRemainingThresholdPercent
        }
        return false
    }
}
