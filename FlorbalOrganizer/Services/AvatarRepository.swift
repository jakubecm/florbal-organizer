import Foundation

/// Cache-first avatar provider backed by the DiceBear API.
/// Concurrent requests for the same avatar share one download.
actor AvatarRepository: AvatarProviding {
    static let shared = AvatarRepository()

    private let cache: AvatarCache
    private let queue: AvatarRequestQueue
    private var inFlight: [String: Task<Data, Error>] = [:]

    init(cache: AvatarCache = AvatarCache(), queue: AvatarRequestQueue = AvatarRequestQueue(client: URLSessionHTTPClient())) {
        self.cache = cache
        self.queue = queue
    }

    func cachedAvatarPNG(style: AvatarStyle, seed: String, look: AvatarLook) async -> Data? {
        await cache.data(for: AvatarCache.key(style: style, seed: seed, look: look))
    }

    func avatarPNG(style: AvatarStyle, seed: String, look: AvatarLook) async throws -> Data {
        let key = AvatarCache.key(style: style, seed: seed, look: look)
        if let cached = await cache.data(for: key) { return cached }
        if let running = inFlight[key] { return try await running.value }

        let url = DiceBearAPI.pngURL(style: style, seed: seed, look: look)
        let task = Task { [queue, cache] in
            let data = try await queue.fetch(url)
            guard Self.isPNG(data) else { throw AvatarError.notAnImage }
            await cache.store(data, for: key)
            return data
        }
        inFlight[key] = task
        defer { inFlight[key] = nil }
        return try await task.value
    }

    func clearCache() async {
        await cache.removeAll()
    }

    nonisolated static func isPNG(_ data: Data) -> Bool {
        data.starts(with: [0x89, 0x50, 0x4E, 0x47])
    }
}
