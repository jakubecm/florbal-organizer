import Foundation

/// Top-level tabs of the app. iPhone shows at most five tabs, the rest lives under "Více".
enum AppTab: String, CaseIterable, Identifiable, Sendable {
    case matches
    case tournament
    case stats
    case roster
    case more

    var id: String { rawValue }

    var title: String {
        switch self {
        case .matches: "Zápasy"
        case .tournament: "Turnaj"
        case .stats: "Statistiky"
        case .roster: "Soupiska"
        case .more: "Více"
        }
    }

    var systemImage: String {
        switch self {
        case .matches: "sportscourt"
        case .tournament: "trophy"
        case .stats: "chart.bar.xaxis"
        case .roster: "person.3"
        case .more: "ellipsis.circle"
        }
    }
}
