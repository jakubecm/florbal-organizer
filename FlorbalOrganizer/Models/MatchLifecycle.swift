import Foundation
import SwiftData

/// Status transitions of a match: live → finished → confirmed (counts in statistics).
@MainActor
enum MatchLifecycle {
    /// Ends play: stops the clock and waits for confirmation.
    static func finish(_ match: Match, at now: Date = .now, in context: ModelContext) {
        var clock = match.clock
        clock.pause(at: now)
        match.clock = clock
        match.status = .finished
        try? context.save()
    }

    /// Returns a finished (not yet confirmed) match to play, e.g. after ending by mistake.
    static func reopen(_ match: Match, in context: ModelContext) {
        guard match.status == .finished else { return }
        match.status = .live
        try? context.save()
    }

    /// A finished match can be confirmed unless it is a tournament draw without a chosen advancing team.
    static func canConfirm(_ match: Match) -> Bool {
        match.status == .finished && !TournamentProgress.needsAdvancingTeam(match)
    }

    /// "Uložit do statistik". Only confirmed matches count in statistics.
    /// For tournament matches the winner (or the chosen team after a draw) advances in the bracket.
    static func confirm(_ match: Match, at now: Date = .now, in context: ModelContext) {
        guard canConfirm(match) else { return }
        if match.clock.isRunning {
            var clock = match.clock
            clock.pause(at: now)
            match.clock = clock
        }
        match.status = .confirmed
        match.confirmedAt = now
        try? context.save()
        try? TournamentProgress.applyResult(of: match, in: context, at: now)
    }

    static func discard(_ match: Match, in context: ModelContext) {
        TournamentProgress.unlink(match, in: context)
        context.delete(match)
        try? context.save()
    }
}
