import Foundation

/// URL building for the DiceBear HTTP API (https://www.dicebear.com/how-to-use/http-api/).
enum DiceBearAPI {
    static let baseURL = URL(string: "https://api.dicebear.com/11.x")!
    /// PNG output is limited to 256 px by the API; one size keeps the cache simple.
    static let pngSize = 256

    static func pngURL(style: AvatarStyle, seed: String, size: Int = pngSize) -> URL {
        var components = URLComponents(url: baseURL.appending(path: style.rawValue).appending(path: "png"), resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "seed", value: seed),
            URLQueryItem(name: "size", value: String(size)),
        ]
        return components.url!
    }
}
