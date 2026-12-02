import Foundation

enum AvatarError: Error, Equatable {
    case invalidResponse
    case httpStatus(Int)
    case rateLimited
    case notAnImage
}

/// Source of avatar PNG data. The app uses `AvatarRepository`; tests and previews can mock it.
protocol AvatarProviding: Sendable {
    func avatarPNG(style: AvatarStyle, seed: String, look: AvatarLook) async throws -> Data
    /// Returns locally cached data without touching the network.
    func cachedAvatarPNG(style: AvatarStyle, seed: String, look: AvatarLook) async -> Data?
}

extension AvatarProviding {
    func avatarPNG(style: AvatarStyle, seed: String) async throws -> Data {
        try await avatarPNG(style: style, seed: seed, look: .random)
    }

    func cachedAvatarPNG(style: AvatarStyle, seed: String) async -> Data? {
        await cachedAvatarPNG(style: style, seed: seed, look: .random)
    }
}
