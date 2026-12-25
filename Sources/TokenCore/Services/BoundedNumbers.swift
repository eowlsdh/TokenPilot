import Foundation

/// Numbers in a tool's files and a provider's answers can be anything, and `Int(_:)` stops the app when a
/// `Double` does not fit.
extension Int {
    /// Far above any real count, and small enough that adding a few of them cannot overflow.
    private static let bound = 100_000_000_000_000_000

    /// Drops the fraction, as `Int(_:)` does, and holds what does not fit at the bound.
    init(bounded value: Double) {
        self = value.isNaN ? 0 : Int(Swift.min(Swift.max(value, -Double(Self.bound)), Double(Self.bound)))
    }

    var bounded: Int { Swift.min(Swift.max(self, -Self.bound), Self.bound) }
}

extension Date {
    /// Seconds since 1970, or milliseconds when the number is too large to be seconds. Nothing past the year 9999.
    init?(epoch raw: Double) {
        let seconds = raw > 1_000_000_000_000 ? raw / 1_000 : raw
        guard abs(seconds) < 253_402_300_800 else { return nil }
        self.init(timeIntervalSince1970: seconds)
    }
}
