import Foundation
import SwiftData

/// How the account should be connected to the roster when saving.
enum AccountPlayerLink: Hashable, Sendable {
    case none
    case existing(UUID)
    /// Create a new field player with the account's name and photo and link it.
    case createNew
}

/// Creates or updates the single local account.
@MainActor
enum AccountStore {
    static func current(in context: ModelContext) -> UserAccount? {
        var descriptor = FetchDescriptor<UserAccount>(sortBy: [SortDescriptor(\.createdAt)])
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    @discardableResult
    static func save(
        name: String,
        photoData: Data?,
        link: AccountPlayerLink,
        newPlayerID: UUID = UUID(),
        newPlayerLook: AvatarLook = .random,
        in context: ModelContext
    ) -> UserAccount {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)

        let linkedID: UUID?
        switch link {
        case .none:
            linkedID = nil
        case .existing(let id):
            linkedID = id
        case .createNew:
            let player = Player(id: newPlayerID, name: trimmed, skills: .defaultForNewPlayer, photoData: photoData, avatarLook: newPlayerLook)
            context.insert(player)
            linkedID = player.id
        }

        let account: UserAccount
        if let existing = current(in: context) {
            existing.name = trimmed
            existing.photoData = photoData
            existing.linkedPlayerID = linkedID
            account = existing
        } else {
            account = UserAccount(name: trimmed, photoData: photoData, linkedPlayerID: linkedID)
            context.insert(account)
        }
        try? context.save()
        return account
    }
}
