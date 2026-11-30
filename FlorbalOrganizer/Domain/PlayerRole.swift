import Foundation

enum PlayerRole: String, CaseIterable, Codable, Sendable, Identifiable {
    case field
    case goalie
    case both

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .field: "Hráč v poli"
        case .goalie: "Brankář"
        case .both: "Pole i brána"
        }
    }

    var shortName: String {
        switch self {
        case .field: "Pole"
        case .goalie: "Brankář"
        case .both: "Oboje"
        }
    }

    var systemImage: String {
        switch self {
        case .field: "figure.hockey"
        case .goalie: "hand.raised.fill"
        case .both: "arrow.triangle.2.circlepath"
        }
    }

    var canPlayGoal: Bool { self != .field }
    var canPlayField: Bool { self != .goalie }
}
