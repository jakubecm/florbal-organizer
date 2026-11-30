import SwiftData

/// Players who took part in a match must be archived instead of deleted, so stats stay intact.
enum PlayerDeletionPolicy {
    @MainActor
    static func canDelete(_ player: Player, in context: ModelContext) -> Bool {
        // TODO(step 7): return false when the player appears in any live/finished/confirmed match.
        true
    }
}
