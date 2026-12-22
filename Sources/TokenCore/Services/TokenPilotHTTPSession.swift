import Foundation

/// Bounded HTTP sessions for provider probes, balance lookups and status polling.
///
/// `URLSession.shared` ships with a 60-second request timeout and a 7-day resource timeout.
/// Provider adapters run concurrently inside one refresh task group and that group waits for
/// every member: a single unreachable endpoint could therefore hold the whole refresh open for
/// minutes, leave `refreshInProgress` true, and make the app look frozen. Every provider HTTP
/// client goes through this factory instead, so the worst case is one bounded timeout.
public enum TokenPilotHTTPSession {
    public static let defaultTimeoutSeconds: TimeInterval = 10

    public static func make(timeoutSeconds: TimeInterval = defaultTimeoutSeconds) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        let bounded = max(timeoutSeconds, 1)
        configuration.timeoutIntervalForRequest = bounded
        configuration.timeoutIntervalForResource = bounded * 2
        configuration.waitsForConnectivity = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.httpShouldSetCookies = false
        return URLSession(configuration: configuration)
    }

    /// One shared bounded session for provider traffic. No cookies, no persistent cache.
    public static let shared: URLSession = make()

    /// A copy of the request whose timeout can never exceed the bounded default.
    /// `URLRequest(url:)` starts at 60 seconds, so callers that never set a timeout still get one.
    public static func bounded(_ request: URLRequest, timeoutSeconds: TimeInterval = defaultTimeoutSeconds) -> URLRequest {
        var copy = request
        let limit = max(timeoutSeconds, 1)
        if copy.timeoutInterval <= 0 || copy.timeoutInterval > limit {
            copy.timeoutInterval = limit
        }
        return copy
    }
}
