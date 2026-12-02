import Foundation
import Testing
@testable import FlorbalOrganizer

/// Scripted HTTP client: returns queued responses in order and records requested URLs.
actor MockHTTPClient: HTTPClient {
    enum Reply {
        case response(status: Int, data: Data = Data(), headers: [String: String] = [:])
        case failure(URLError.Code)
    }

    private var replies: [Reply]
    private(set) var requestedURLs: [URL] = []

    init(_ replies: [Reply]) {
        self.replies = replies
    }

    func data(for request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let url = request.url!
        requestedURLs.append(url)
        guard !replies.isEmpty else { throw URLError(.notConnectedToInternet) }
        switch replies.removeFirst() {
        case let .response(status, data, headers):
            return (data, HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers)!)
        case let .failure(code):
            throw URLError(code)
        }
    }
}

/// Records requested sleeps instead of waiting.
actor SleepRecorder {
    private(set) var durations: [Duration] = []
    func record(_ duration: Duration) { durations.append(duration) }
}

private let pngBytes = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x01])
private let fixedNow = ContinuousClock.now

private func makeQueue(_ client: MockHTTPClient, recorder: SleepRecorder, maxRetries: Int = 3) -> AvatarRequestQueue {
    AvatarRequestQueue(
        client: client,
        minimumInterval: .milliseconds(200),
        maxRetries: maxRetries,
        baseBackoff: .seconds(1),
        sleep: { await recorder.record($0) },
        now: { fixedNow }
    )
}

private func tempDirectory() -> URL {
    FileManager.default.temporaryDirectory.appending(path: "AvatarTests-\(UUID().uuidString)", directoryHint: .isDirectory)
}

struct DiceBearAPITests {
    @Test func pngURLUsesVersionStyleSeedAndSize() {
        let url = DiceBearAPI.pngURL(style: .openPeeps, seed: "ABC-123")
        #expect(url.absoluteString == "https://api.dicebear.com/11.x/open-peeps/png?seed=ABC-123&size=256")
    }

    @Test func allStylesAreAttributed() {
        for style in AvatarStyle.allCases {
            #expect(style.attribution.contains("CC0"))
        }
    }
}

struct AvatarRequestQueueTests {
    @Test func retriesAfterRateLimitUsingRetryAfterHeader() async throws {
        let client = MockHTTPClient([
            .response(status: 429, headers: ["Retry-After": "2"]),
            .response(status: 200, data: pngBytes),
        ])
        let recorder = SleepRecorder()
        let data = try await makeQueue(client, recorder: recorder).fetch(URL(string: "https://example.test/a")!)

        #expect(data == pngBytes)
        #expect(await client.requestedURLs.count == 2)
        #expect(await recorder.durations.contains(.seconds(2)))
    }

    @Test func rateLimitWithoutHeaderUsesExponentialBackoff() async throws {
        let client = MockHTTPClient([
            .response(status: 429),
            .response(status: 429),
            .response(status: 200, data: pngBytes),
        ])
        let recorder = SleepRecorder()
        _ = try await makeQueue(client, recorder: recorder).fetch(URL(string: "https://example.test/a")!)

        let durations = await recorder.durations
        #expect(durations.contains(.seconds(1)))
        #expect(durations.contains(.seconds(2)))
    }

    @Test func givesUpAfterMaxRetries() async {
        let client = MockHTTPClient(Array(repeating: .response(status: 429), count: 5))
        let recorder = SleepRecorder()
        await #expect(throws: AvatarError.rateLimited) {
            try await makeQueue(client, recorder: recorder, maxRetries: 2).fetch(URL(string: "https://example.test/a")!)
        }
        #expect(await client.requestedURLs.count == 3)
    }

    @Test func clientErrorIsNotRetried() async {
        let client = MockHTTPClient([.response(status: 404), .response(status: 200, data: pngBytes)])
        let recorder = SleepRecorder()
        await #expect(throws: AvatarError.httpStatus(404)) {
            try await makeQueue(client, recorder: recorder).fetch(URL(string: "https://example.test/a")!)
        }
        #expect(await client.requestedURLs.count == 1)
    }

    @Test func transientNetworkErrorIsRetried() async throws {
        let client = MockHTTPClient([.failure(.timedOut), .response(status: 200, data: pngBytes)])
        let recorder = SleepRecorder()
        let data = try await makeQueue(client, recorder: recorder).fetch(URL(string: "https://example.test/a")!)
        #expect(data == pngBytes)
    }

    @Test func consecutiveRequestsAreSpacedByMinimumInterval() async throws {
        let client = MockHTTPClient([.response(status: 200, data: pngBytes), .response(status: 200, data: pngBytes)])
        let recorder = SleepRecorder()
        let queue = makeQueue(client, recorder: recorder)
        _ = try await queue.fetch(URL(string: "https://example.test/a")!)
        _ = try await queue.fetch(URL(string: "https://example.test/b")!)
        #expect(await recorder.durations == [.milliseconds(200)])
    }
}

struct AvatarRepositoryTests {
    @Test func secondRequestIsServedFromCache() async throws {
        let client = MockHTTPClient([.response(status: 200, data: pngBytes)])
        let recorder = SleepRecorder()
        let repository = AvatarRepository(cache: AvatarCache(directory: tempDirectory()), queue: makeQueue(client, recorder: recorder))

        let first = try await repository.avatarPNG(style: .notionists, seed: "seed-1")
        let second = try await repository.avatarPNG(style: .notionists, seed: "seed-1")

        #expect(first == pngBytes && second == pngBytes)
        #expect(await client.requestedURLs.count == 1)
        #expect(await repository.cachedAvatarPNG(style: .notionists, seed: "seed-1") == pngBytes)
    }

    @Test func cacheSurvivesNewRepositoryInstance() async throws {
        let directory = tempDirectory()
        let client = MockHTTPClient([.response(status: 200, data: pngBytes)])
        let recorder = SleepRecorder()
        _ = try await AvatarRepository(cache: AvatarCache(directory: directory), queue: makeQueue(client, recorder: recorder))
            .avatarPNG(style: .lorelei, seed: "x")

        let offlineClient = MockHTTPClient([])
        let offline = AvatarRepository(cache: AvatarCache(directory: directory), queue: makeQueue(offlineClient, recorder: recorder))
        let data = try await offline.avatarPNG(style: .lorelei, seed: "x")
        #expect(data == pngBytes)
        #expect(await offlineClient.requestedURLs.isEmpty)
    }

    @Test func nonImageResponseIsRejectedAndNotCached() async {
        let client = MockHTTPClient([.response(status: 200, data: Data("<html>".utf8))])
        let recorder = SleepRecorder()
        let repository = AvatarRepository(cache: AvatarCache(directory: tempDirectory()), queue: makeQueue(client, recorder: recorder))
        await #expect(throws: AvatarError.notAnImage) {
            try await repository.avatarPNG(style: .thumbs, seed: "s")
        }
        #expect(await repository.cachedAvatarPNG(style: .thumbs, seed: "s") == nil)
    }

    @Test func cacheKeySanitizesSeed() {
        #expect(AvatarCache.key(style: .shapes, seed: "a/b c") == "shapes-a_b_c-256.png")
    }

    @Test func lookAddsTagsForSupportedStyles() throws {
        let masculine = DiceBearAPI.pngURL(style: .notionists, seed: "s", look: .masculine)
        let feminine = DiceBearAPI.pngURL(style: .pixelArt, seed: "s", look: .feminine)
        func tags(_ url: URL) -> String? {
            URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "tags" }?.value
        }
        #expect(tags(masculine) == "hairLength:short,hairLength:bald")
        #expect(tags(feminine) == "hairLength:long,!facialHair")
        #expect(feminine.absoluteString.hasPrefix("https://api.dicebear.com/11.x/pixel-art/png?seed=s&size=256&tags="))
    }

    @Test func masculineLookTurnsOffAccessories() {
        let url = DiceBearAPI.pngURL(style: .lorelei, seed: "s", look: .masculine).absoluteString
        #expect(url.contains("hairAccessoriesProbability=0") && url.contains("earringsProbability=0"))
        #expect(DiceBearAPI.lookOptions(for: .feminine, style: .lorelei).isEmpty)
        #expect(DiceBearAPI.lookOptions(for: .masculine, style: .notionists).isEmpty)
    }

    @Test func randomLookOrUnsupportedStyleSendsNoTags() {
        #expect(DiceBearAPI.pngURL(style: .notionists, seed: "s", look: .random) == DiceBearAPI.pngURL(style: .notionists, seed: "s"))
        #expect(DiceBearAPI.tags(for: .feminine, style: .thumbs) == nil)
        #expect(DiceBearAPI.tags(for: .masculine, style: .shapes) == nil)
    }

    @Test func cacheKeyKeepsLegacyNameForRandomAndSeparatesLooks() {
        #expect(AvatarCache.key(style: .notionists, seed: "s", look: .random) == "notionists-s-256.png")
        #expect(AvatarCache.key(style: .notionists, seed: "s", look: .masculine) == "notionists-s-masculine-256.png")
        #expect(AvatarCache.key(style: .notionists, seed: "s", look: .feminine) != AvatarCache.key(style: .notionists, seed: "s", look: .masculine))
        // A look that changes nothing for the style shares the plain file.
        #expect(AvatarCache.key(style: .thumbs, seed: "s", look: .feminine) == "thumbs-s-256.png")
    }
}
