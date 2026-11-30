import Foundation

/// Serializes avatar downloads, keeps them under the API rate limit (10 PNG req/s)
/// and retries on HTTP 429 or transient failures with backoff.
actor AvatarRequestQueue {
    typealias Sleeper = @Sendable (Duration) async throws -> Void

    private let client: any HTTPClient
    private let minimumInterval: Duration
    private let maxRetries: Int
    private let baseBackoff: Duration
    private let sleep: Sleeper
    private let now: @Sendable () -> ContinuousClock.Instant

    private var nextAllowedStart: ContinuousClock.Instant?

    init(
        client: any HTTPClient,
        minimumInterval: Duration = .milliseconds(200),
        maxRetries: Int = 3,
        baseBackoff: Duration = .seconds(1),
        sleep: @escaping Sleeper = { try await Task.sleep(for: $0) },
        now: @escaping @Sendable () -> ContinuousClock.Instant = { ContinuousClock.now }
    ) {
        self.client = client
        self.minimumInterval = minimumInterval
        self.maxRetries = maxRetries
        self.baseBackoff = baseBackoff
        self.sleep = sleep
        self.now = now
    }

    func fetch(_ url: URL) async throws -> Data {
        var attempt = 0
        while true {
            try await waitForSlot()
            do {
                let (data, response) = try await client.data(for: URLRequest(url: url, timeoutInterval: 15))
                switch response.statusCode {
                case 200..<300:
                    return data
                case 429:
                    guard attempt < maxRetries else { throw AvatarError.rateLimited }
                    try await sleep(retryAfter(response) ?? backoff(for: attempt))
                case 500..<600:
                    guard attempt < maxRetries else { throw AvatarError.httpStatus(response.statusCode) }
                    try await sleep(backoff(for: attempt))
                default:
                    throw AvatarError.httpStatus(response.statusCode)
                }
            } catch let error as URLError where error.code != .cancelled {
                guard attempt < maxRetries else { throw error }
                try await sleep(backoff(for: attempt))
            }
            attempt += 1
        }
    }

    /// Reserves the next start slot before suspending, so concurrent callers queue up correctly.
    private func waitForSlot() async throws {
        let current = now()
        let start = max(current, nextAllowedStart ?? current)
        nextAllowedStart = start.advanced(by: minimumInterval)
        let delay = current.duration(to: start)
        if delay > .zero {
            try await sleep(delay)
        }
    }

    private func backoff(for attempt: Int) -> Duration {
        baseBackoff * (1 << attempt)
    }

    private func retryAfter(_ response: HTTPURLResponse) -> Duration? {
        guard let value = response.value(forHTTPHeaderField: "Retry-After"), let seconds = Double(value), seconds >= 0 else {
            return nil
        }
        return .milliseconds(Int(min(seconds, 30) * 1000))
    }
}
