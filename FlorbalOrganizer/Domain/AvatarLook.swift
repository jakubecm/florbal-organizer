import Foundation

/// Whether a generated avatar should look like a man or a woman.
/// It only steers the drawing (hair length, facial hair); it is not used anywhere else.
enum AvatarLook: String, CaseIterable, Codable, Sendable, Identifiable {
    case random
    case masculine
    case feminine

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .masculine: "Muž"
        case .feminine: "Žena"
        case .random: "Náhodně"
        }
    }
}
