import Foundation

/// Stopwatch of a match that survives app restarts: elapsed time is derived from
/// persisted `accumulatedSeconds` plus the current running period (`runningSince`).
struct MatchClock: Equatable, Sendable {
    var accumulatedSeconds: Double
    var runningSince: Date?

    var isRunning: Bool { runningSince != nil }

    func elapsed(at now: Date) -> TimeInterval {
        guard let runningSince else { return accumulatedSeconds }
        return accumulatedSeconds + max(0, now.timeIntervalSince(runningSince))
    }

    mutating func start(at now: Date) {
        guard runningSince == nil else { return }
        runningSince = now
    }

    mutating func pause(at now: Date) {
        guard runningSince != nil else { return }
        accumulatedSeconds = elapsed(at: now)
        runningSince = nil
    }

    /// Match minute as written on a score sheet: 0:00–0:59 → 1st minute.
    func minute(at now: Date) -> Int {
        Int(elapsed(at: now) / 60) + 1
    }

    /// "mm:ss" (or "h:mm:ss" past an hour).
    static func format(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let hours = total / 3600, minutes = (total % 3600) / 60, secs = total % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, secs)
            : String(format: "%02d:%02d", minutes, secs)
    }
}

/// Scorer/assist selection for a goal, normalized to the rules:
/// both optional, only players of the scoring team, assist requires a scorer and differs from them.
struct GoalDraft: Equatable, Sendable {
    var scorerID: UUID?
    var assistID: UUID?

    func normalized(teamPlayerIDs: Set<UUID>) -> GoalDraft {
        let scorer = scorerID.flatMap { teamPlayerIDs.contains($0) ? $0 : nil }
        var assist = assistID.flatMap { teamPlayerIDs.contains($0) ? $0 : nil }
        if scorer == nil || assist == scorer { assist = nil }
        return GoalDraft(scorerID: scorer, assistID: assist)
    }
}
