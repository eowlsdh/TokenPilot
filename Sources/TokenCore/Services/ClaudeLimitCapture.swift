import Foundation

/// Keeps the usage numbers from the JSON Claude Code hands its status line command.
///
/// That document also carries the working directory, the transcript path and the session ID. `Reading`
/// has no field for them, so they cannot reach the file. This runs on every status line render: it opens
/// no settings, history or keychain, only the one file it writes.
public enum ClaudeLimitCapture {
    struct Reading: Encodable, Equatable {
        struct Model: Encodable, Equatable {
            var displayName: String?
        }

        struct Usage: Encodable, Equatable {
            var inputTokens: Int
            var outputTokens: Int
            var cacheCreationInputTokens: Int
            var cacheReadInputTokens: Int
        }

        struct Context: Encodable, Equatable {
            var usedPercentage: Double?
            var currentUsage: Usage
        }

        struct Window: Encodable, Equatable {
            var usedPercentage: Double
            var resetsAt: Int?
        }

        struct Limits: Encodable, Equatable {
            var fiveHour: Window?
            var sevenDay: Window?

            /// The windows that have not reset yet, or nil when there is none.
            func live(at now: Date) -> Limits? {
                func live(_ window: Window?) -> Window? {
                    guard let reset = window?.resetsAt else { return window }
                    return TimeInterval(reset) > now.timeIntervalSince1970 ? window : nil
                }
                let limits = Limits(fiveHour: live(fiveHour), sevenDay: live(sevenDay))
                return limits.fiveHour == nil && limits.sevenDay == nil ? nil : limits
            }
        }

        struct Cost: Encodable, Equatable {
            var totalCostUsd: Double
        }

        var model: Model
        var contextWindow: Context
        var rateLimits: Limits?
        var cost: Cost?
    }

    static let maximumInputBytes = 1_048_576
    /// How long a saved reading outranks one that looks older. The adapter calls the file stale after the
    /// same five minutes, so a limit that really dropped (a plan upgrade) is at most that late.
    static let settlingInterval: TimeInterval = 300

    /// The file the Claude adapter reads by default. In a sandboxed build it is inside the app's container.
    public static var defaultFileURL: URL {
        URL(fileURLWithPath: expandTilde(AppSettings().claudeStatusFilePath))
    }

    /// Saves the reading in `input` and returns a status line for it, or nil when the input is not a JSON
    /// object. Nothing is written then: an empty file would erase limits that are still true.
    public static func record(_ input: Data, to file: URL = defaultFileURL, now: Date = Date()) throws -> String? {
        guard input.count <= maximumInputBytes, let reported = Self.reading(from: input) else { return nil }
        // A window that has reset says nothing about now.
        var reading = reported
        reading.rateLimits = reported.rateLimits?.live(at: now)

        let saved = (try? Data(contentsOf: file)).flatMap(Self.reading(from:))
        let savedAt = (try? FileManager.default.attributesOfItem(atPath: file.path))?[.modificationDate] as? Date
        if let saved, let savedAt, !supersedes(reported, saved, savedAt: savedAt, now: now) {
            return line(for: reading)
        }

        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.outputFormatting = .sortedKeys
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(reading).write(to: file, options: .atomic)
        return line(for: reading)
    }

    /// Removes the saved reading, so the app goes back to "not connected" after the user disconnects.
    public static func forget(file: URL = defaultFileURL) throws {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        try FileManager.default.removeItem(at: file)
    }

    /// Every open Claude Code session reports the limits it last saw, so an idle one can come in after a busy
    /// one with older numbers. The file's date is the reading's age, which is why an older reading is dropped
    /// whole instead of being merged into a file that would then look new.
    static func supersedes(_ new: Reading, _ saved: Reading, savedAt: Date, now: Date) -> Bool {
        guard let old = saved.rateLimits?.live(at: now) else { return true }
        // A session has no limits until its first response, and an API key never has any. One that still
        // names a window that has reset had its last response before that.
        guard let limits = new.rateLimits, limits == limits.live(at: now) else { return false }
        guard (0..<settlingInterval).contains(now.timeIntervalSince(savedAt)) else { return true }
        return !isOlder(limits.fiveHour, than: old.fiveHour) && !isOlder(limits.sevenDay, than: old.sevenDay)
    }

    /// Usage only grows inside one window, so the same reset with less used is an earlier reading.
    private static func isOlder(_ new: Reading.Window?, than saved: Reading.Window?) -> Bool {
        guard let new, let saved, let newReset = new.resetsAt, let savedReset = saved.resetsAt else { return false }
        if abs(newReset - savedReset) <= 60 { return new.usedPercentage < saved.usedPercentage }
        return newReset < savedReset
    }

    static func reading(from data: Data) -> Reading? {
        guard let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return nil }
        let model = dictionary(json["model"])
        let context = dictionary(json["context_window"])
        let usage = dictionary(context?["current_usage"])
        let limits = dictionary(json["rate_limits"])
        let windows = Reading.Limits(fiveHour: window(limits?["five_hour"]), sevenDay: window(limits?["seven_day"]))
        let cost = number(dictionary(json["cost"])?["total_cost_usd"])

        return Reading(
            model: .init(displayName: text(model?["display_name"])),
            contextWindow: .init(
                usedPercentage: number(context?["used_percentage"]),
                currentUsage: .init(
                    inputTokens: count(usage?["input_tokens"]),
                    outputTokens: count(usage?["output_tokens"]),
                    cacheCreationInputTokens: count(usage?["cache_creation_input_tokens"]),
                    cacheReadInputTokens: count(usage?["cache_read_input_tokens"])
                )
            ),
            rateLimits: windows.fiveHour == nil && windows.sevenDay == nil ? nil : windows,
            cost: cost.flatMap { $0 >= 0 ? .init(totalCostUsd: $0) : nil }
        )
    }

    /// Shown when the user had no status line of their own.
    static func line(for reading: Reading) -> String {
        var parts = [reading.model.displayName ?? "Claude"]
        if let used = reading.rateLimits?.fiveHour?.usedPercentage { parts.append("5h \(Int(used))% used") }
        if let used = reading.rateLimits?.sevenDay?.usedPercentage { parts.append("7d \(Int(used))% used") }
        return parts.joined(separator: " · ")
    }

    private static func window(_ value: Any?) -> Reading.Window? {
        guard let window = dictionary(value), let used = number(window["used_percentage"]) else { return nil }
        let reset = dateValue(window["resets_at"])?.timeIntervalSince1970
        return Reading.Window(usedPercentage: min(max(used, 0), 100), resetsAt: reset.flatMap { Int(exactly: $0.rounded()) })
    }

    /// JSON `true` also arrives as an `NSNumber`, and would read as 1%.
    private static func number(_ value: Any?) -> Double? {
        guard let number = value as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(), number.doubleValue.isFinite else { return nil }
        return number.doubleValue
    }

    private static func count(_ value: Any?) -> Int {
        number(value).flatMap { Int(exactly: $0.rounded()) }.map { max($0, 0) } ?? 0
    }

    /// The name is printed in a terminal, so control characters go with the extra spaces.
    private static func text(_ value: Any?) -> String? {
        guard let value = value as? String else { return nil }
        let words = value.components(separatedBy: .whitespacesAndNewlines.union(.controlCharacters)).filter { !$0.isEmpty }
        return words.isEmpty ? nil : String(words.joined(separator: " ").prefix(120))
    }
}

/// Where the 5-hour and weekly limits stand, as the provider settings say it.
public enum ClaudeLimitConnection: Equatable, Sendable {
    case notConnected
    /// Readings arrive, but none has a limit yet.
    case waiting
    case connected

    public init(snapshot: ProviderSnapshot?) {
        guard let snapshot, snapshot.dataSource == .officialStatusline else {
            self = .notConnected
            return
        }
        self = snapshot.fiveHour != nil || snapshot.weekly != nil ? .connected : .waiting
    }
}
