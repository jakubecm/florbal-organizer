import Foundation

/// DiceBear styles used by the app. All are CC0 1.0 (verified on dicebear.com/licenses, 2026-11).
enum AvatarStyle: String, CaseIterable, Codable, Sendable, Identifiable {
    case notionists
    case lorelei
    case openPeeps = "open-peeps"
    case thumbs
    case pixelArt = "pixel-art"
    /// Abstract shapes, used for tournament team logos.
    case shapes

    var id: String { rawValue }

    static let defaultPlayer: AvatarStyle = .notionists
    static let teamLogo: AvatarStyle = .shapes
    /// Styles offered in the player profile.
    static let playerStyles: [AvatarStyle] = [.notionists, .lorelei, .openPeeps, .thumbs, .pixelArt]

    /// Styles whose variants are tagged by hair length and facial hair, so `AvatarLook` changes the drawing.
    /// Checked by rendering: Open Peeps ignores the tags in practice, Thumbs and Shapes have no hair.
    var supportsLook: Bool {
        switch self {
        case .notionists, .lorelei, .pixelArt: true
        case .openPeeps, .thumbs, .shapes: false
        }
    }

    var displayName: String {
        switch self {
        case .notionists: "Notionists"
        case .lorelei: "Lorelei"
        case .openPeeps: "Open Peeps"
        case .thumbs: "Thumbs"
        case .pixelArt: "Pixel Art"
        case .shapes: "Shapes"
        }
    }

    /// Credit line required/recommended by the style's license page.
    var attribution: String {
        switch self {
        case .notionists: "Notionists – remix „Notionists“ od Zoish (CC0 1.0)"
        case .lorelei: "Lorelei – remix „Lorelei“ od Lisa Wischofsky (CC0 1.0)"
        case .openPeeps: "Open Peeps – remix „Open Peeps“ od Pablo Stanley (CC0 1.0)"
        case .thumbs: "Thumbs – DiceBear (CC0 1.0)"
        case .pixelArt: "Pixel Art – DiceBear (CC0 1.0)"
        case .shapes: "Shapes – DiceBear (CC0 1.0)"
        }
    }
}
