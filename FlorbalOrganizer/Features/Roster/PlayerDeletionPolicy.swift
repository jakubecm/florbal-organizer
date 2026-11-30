import Foundation
import SwiftData

/// Players who took part in a match must be archived instead of deleted, so stats stay intact.
enum PlayerDeletionPolicy {
    @MainActor
    static func canDelete(_ player: Player, in context: ModelContext) -> Bool {
        !hasPlayedAnyMatch(player.id, in: context)
    }

    @MainActor
    static func hasPlayedAnyMatch(_ playerID: UUID, in context: ModelContext) -> Bool {
        // Participants are a Codable array, so filter in memory (match counts are small).
        let matches = (try? context.fetch(FetchDescriptor<Match>())) ?? []
        return matches.contains { match in match.participants.contains { $0.playerID == playerID } }
    }
}
