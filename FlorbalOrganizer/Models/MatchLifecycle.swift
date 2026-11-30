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

    /// "Uložit do statistik". Only confirmed matches count in statistics.
    static func confirm(_ match: Match, at now: Date = .now, in context: ModelContext) {
        guard match.status != .live else { return }
        if match.clock.isRunning {
            var clock = match.clock
            clock.pause(at: now)
            match.clock = clock
        }
        match.status = .confirmed
        match.confirmedAt = now
        try? context.save()
    }

    static func discard(_ match: Match, in context: ModelContext) {
        context.delete(match)
        try? context.save()
    }
}
