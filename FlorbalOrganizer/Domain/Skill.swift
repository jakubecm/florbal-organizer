import Foundation

/// A rated ability of a field player. Values are whole numbers in `Skill.range`.
///
/// To add a new skill, add a case here. Players store ratings keyed by `rawValue`,
/// so existing data stays valid and missing ratings read as 0.
enum Skill: String, CaseIterable, Codable, Sendable, Identifiable {
    case shooting
    case passing
    case technique
    case speed

    static let range: ClosedRange<Int> = 0...5

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .shooting: "Střela"
        case .passing: "Přihrávka"
        case .technique: "Technika"
        case .speed: "Rychlost"
        }
    }

    var systemImage: String {
        switch self {
        case .shooting: "scope"
        case .passing: "arrow.left.arrow.right"
        case .technique: "wand.and.stars"
        case .speed: "hare"
        }
    }
}

/// Value type wrapper over a skill dictionary. Missing keys read as 0, values are clamped.
struct SkillRatings: Hashable, Sendable {
    private(set) var values: [String: Int]

    init(values: [String: Int] = [:]) {
        self.values = values.mapValues(Self.clamp)
    }

    init(_ ratings: [Skill: Int]) {
        self.init(values: Dictionary(uniqueKeysWithValues: ratings.map { ($0.key.rawValue, $0.value) }))
    }

    subscript(skill: Skill) -> Int {
        get { values[skill.rawValue] ?? 0 }
        set { values[skill.rawValue] = Self.clamp(newValue) }
    }

    /// Sum over all currently known skills (unknown legacy keys are ignored).
    var total: Int {
        Skill.allCases.reduce(0) { $0 + self[$1] }
    }

    static var maxTotal: Int { Skill.allCases.count * Skill.range.upperBound }

    /// Starting ratings for a new player: the middle value (3) for every skill.
    static var defaultForNewPlayer: SkillRatings {
        SkillRatings(Dictionary(uniqueKeysWithValues: Skill.allCases.map { ($0, 3) }))
    }

    private static func clamp(_ value: Int) -> Int {
        min(max(value, Skill.range.lowerBound), Skill.range.upperBound)
    }
}
