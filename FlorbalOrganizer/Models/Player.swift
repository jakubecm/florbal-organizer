import Foundation
import SwiftData

@Model
final class Player {
    @Attribute(.unique) var id: UUID
    var name: String
    @Attribute(.externalStorage) var photoData: Data?
    var avatarStyle: String
    var avatarSeed: String
    var roleRaw: String
    var skillValues: [String: Int]
    var isArchived: Bool
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        role: PlayerRole = .field,
        skills: SkillRatings = SkillRatings(),
        photoData: Data? = nil,
        avatarStyle: String = Player.defaultAvatarStyle,
        createdAt: Date = .now
    ) {
        self.id = id
        self.name = name
        self.photoData = photoData
        self.avatarStyle = avatarStyle
        self.avatarSeed = id.uuidString
        self.roleRaw = role.rawValue
        self.skillValues = skills.values
        self.isArchived = false
        self.createdAt = createdAt
    }

    static let defaultAvatarStyle = "notionists"

    var role: PlayerRole {
        get { PlayerRole(rawValue: roleRaw) ?? .field }
        set { roleRaw = newValue.rawValue }
    }

    var skills: SkillRatings {
        get { SkillRatings(values: skillValues) }
        set { skillValues = newValue.values }
    }

    var initials: String { NameFormatting.initials(of: name) }
}
