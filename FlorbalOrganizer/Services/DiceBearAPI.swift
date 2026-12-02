import Foundation

/// URL building for the DiceBear HTTP API (https://www.dicebear.com/how-to-use/http-api/).
enum DiceBearAPI {
    static let baseURL = URL(string: "https://api.dicebear.com/11.x")!
    /// PNG output is limited to 256 px by the API; one size keeps the cache simple.
    static let pngSize = 256

    static func pngURL(style: AvatarStyle, seed: String, look: AvatarLook = .random, size: Int = pngSize) -> URL {
        var components = URLComponents(url: baseURL.appending(path: style.rawValue).appending(path: "png"), resolvingAgainstBaseURL: false)!
        var items = [
            URLQueryItem(name: "seed", value: seed),
            URLQueryItem(name: "size", value: String(size)),
        ]
        if let tags = tags(for: look, style: style) {
            items.append(URLQueryItem(name: "tags", value: tags))
        }
        items += lookOptions(for: look, style: style).map { URLQueryItem(name: $0.name, value: $0.value) }
        components.queryItems = items
        return components.url!
    }

    /// DiceBear has no gender option; it recommends filtering variants by tags
    /// (https://www.dicebear.com/customize/gender/). Short hair (beard allowed) vs. long hair without beard.
    /// The seed still decides everything else, so switching the look keeps the face.
    static func tags(for look: AvatarLook, style: AvatarStyle) -> String? {
        guard style.supportsLook else { return nil }
        switch look {
        case .random: return nil
        case .masculine: return "hairLength:short,hairLength:bald"
        case .feminine: return "hairLength:long,!facialHair"
        }
    }

    /// Accessories that hair tags do not cover (flowers in hair, earrings) are switched off for the masculine look.
    static func lookOptions(for look: AvatarLook, style: AvatarStyle) -> [(name: String, value: String)] {
        guard look == .masculine else { return [] }
        switch style {
        case .lorelei: return [("hairAccessoriesProbability", "0"), ("earringsProbability", "0")]
        case .pixelArt: return [("accessoriesProbability", "0")]
        default: return []
        }
    }
}
