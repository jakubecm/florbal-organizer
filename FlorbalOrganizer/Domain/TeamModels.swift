import Foundation

/// Value snapshot of a player used by pure domain logic (no SwiftData).
struct PlayerSnapshot: Hashable, Sendable, Identifiable {
    let id: UUID
    var name: String
    var role: PlayerRole
    var skills: SkillRatings

    init(id: UUID = UUID(), name: String, role: PlayerRole = .field, skills: SkillRatings = SkillRatings()) {
        self.id = id
        self.name = name
        self.role = role
        self.skills = skills
    }
}

/// One team produced by the balancer. The goalie does not count towards strength.
struct BalancedTeam: Hashable, Sendable {
    var goalie: PlayerSnapshot?
    var fieldPlayers: [PlayerSnapshot]

    init(goalie: PlayerSnapshot? = nil, fieldPlayers: [PlayerSnapshot] = []) {
        self.goalie = goalie
        self.fieldPlayers = fieldPlayers
    }

    var members: [PlayerSnapshot] { (goalie.map { [$0] } ?? []) + fieldPlayers }
    var size: Int { fieldPlayers.count + (goalie == nil ? 0 : 1) }
    var strength: TeamStrength { TeamStrength(fieldPlayers: fieldPlayers) }

    /// Order-independent identity of the team composition.
    var canonicalKey: String {
        let field = fieldPlayers.map(\.id.uuidString).sorted().joined(separator: ",")
        return "G:\(goalie?.id.uuidString ?? "-")|F:\(field)"
    }
}

/// Sum of field players' skills, total and per skill.
struct TeamStrength: Equatable, Sendable {
    var total: Int
    var perSkill: [Skill: Int]

    init(fieldPlayers: [PlayerSnapshot]) {
        var perSkill: [Skill: Int] = [:]
        for skill in Skill.allCases {
            perSkill[skill] = fieldPlayers.reduce(0) { $0 + $1.skills[skill] }
        }
        self.perSkill = perSkill
        self.total = perSkill.values.reduce(0, +)
    }

    subscript(skill: Skill) -> Int { perSkill[skill] ?? 0 }
}

extension Array where Element == BalancedTeam {
    /// Canonical key of a whole split; independent of team order.
    var canonicalKey: String { map(\.canonicalKey).sorted().joined(separator: "#") }
}
