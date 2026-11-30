import Foundation

/// One slot of a knockout bracket. Teams are referenced by tournament team ID.
struct BracketMatch: Codable, Hashable, Sendable, Identifiable {
    let id: UUID
    /// 0 = first round; the last round is the final.
    let round: Int
    /// Position within the round (top to bottom).
    let slot: Int
    var homeTeamID: UUID?
    var awayTeamID: UUID?
    var winnerTeamID: UUID?
    /// First-round pairing against a free draw; the present team advances without playing.
    var isBye = false
    /// The played `Match` once the bracket match has been started.
    var matchID: UUID?
    var isThirdPlace = false

    var teamIDs: [UUID] { [homeTeamID, awayTeamID].compactMap { $0 } }
    var isFinished: Bool { winnerTeamID != nil }
    /// Both teams known, not decided, not a bye.
    var isReady: Bool { homeTeamID != nil && awayTeamID != nil && winnerTeamID == nil && !isBye }

    var loserTeamID: UUID? {
        guard let winnerTeamID, !isBye else { return nil }
        return teamIDs.first { $0 != winnerTeamID }
    }
}

/// Full state of a knockout bracket; Codable so it can be persisted on the tournament.
struct BracketState: Codable, Hashable, Sendable {
    var rounds: [[BracketMatch]]
    var thirdPlace: BracketMatch?
    let teamCount: Int

    var final: BracketMatch? { rounds.last?.first }
    var champion: UUID? { final?.winnerTeamID }
    var runnerUp: UUID? { final?.loserTeamID }
    var thirdPlaceTeam: UUID? { thirdPlace?.winnerTeamID }

    var isFinished: Bool {
        guard let final, final.isFinished else { return false }
        return thirdPlace?.isFinished ?? true
    }

    var allMatches: [BracketMatch] { rounds.flatMap { $0 } + (thirdPlace.map { [$0] } ?? []) }

    /// Matches that can be played right now, in bracket order (third place before the final).
    var playableMatches: [BracketMatch] {
        let ready = allMatches.filter(\.isReady)
        return ready.sorted { a, b in
            if a.round != b.round { return a.round < b.round }
            if a.isThirdPlace != b.isThirdPlace { return a.isThirdPlace }
            return a.slot < b.slot
        }
    }

    func match(id: UUID) -> BracketMatch? {
        allMatches.first { $0.id == id }
    }

    /// Czech round name counted from the final.
    func roundName(_ round: Int) -> String {
        switch rounds.count - 1 - round {
        case 0: "Finále"
        case 1: "Semifinále"
        case 2: "Čtvrtfinále"
        case 3: "Osmifinále"
        default: "\(round + 1). kolo"
        }
    }
}

enum BracketError: Error, Equatable {
    case unknownMatch
    case notReady
    /// The bracket match is already linked to a played match.
    case alreadyStarted
    case invalidWinner
    /// The result cannot change because a following match has already started or finished.
    case followingMatchStarted
}

/// Single-elimination bracket with byes and an optional third-place match.
///
/// - Size `P` = smallest power of two ≥ team count; `P − N` byes go to the top seeds.
/// - Seeds are placed in the standard order (1 vs P, P/2 vs P/2+1, …), so a bye never meets a bye.
/// - The winner of `(round, slot)` moves to `(round + 1, slot / 2)`, home when `slot` is even.
/// - Semifinal losers meet in the third-place match (only possible with 4+ teams).
enum BracketEngine {
    /// Creates a bracket. `seededTeamIDs[0]` is seed 1 (shuffle before calling for a random draw).
    static func create(seededTeamIDs: [UUID], includeThirdPlace: Bool) -> BracketState {
        let teams = uniqued(seededTeamIDs)
        guard teams.count >= 2 else {
            return BracketState(rounds: [], thirdPlace: nil, teamCount: teams.count)
        }

        let size = bracketSize(for: teams.count)
        let roundCount = Int(log2(Double(size)))
        let positions = seedPositions(size: size)

        var rounds: [[BracketMatch]] = (0..<roundCount).map { round in
            let matchesInRound = size >> (round + 1)
            return (0..<matchesInRound).map { BracketMatch(id: UUID(), round: round, slot: $0) }
        }

        func team(forSeed seed: Int) -> UUID? {
            seed <= teams.count ? teams[seed - 1] : nil
        }
        for slot in rounds[0].indices {
            rounds[0][slot].homeTeamID = team(forSeed: positions[2 * slot])
            rounds[0][slot].awayTeamID = team(forSeed: positions[2 * slot + 1])
        }

        let hasThirdPlace = includeThirdPlace && supportsThirdPlace(teamCount: teams.count)
        var state = BracketState(
            rounds: rounds,
            thirdPlace: hasThirdPlace ? BracketMatch(id: UUID(), round: roundCount - 1, slot: 0, isThirdPlace: true) : nil,
            teamCount: teams.count
        )

        // Byes: the present team advances immediately.
        for slot in state.rounds[0].indices {
            let match = state.rounds[0][slot]
            if let only = match.teamIDs.first, match.teamIDs.count == 1 {
                state.rounds[0][slot].isBye = true
                state.rounds[0][slot].winnerTeamID = only
                place(only, from: state.rounds[0][slot], in: &state)
            }
        }
        return state
    }

    /// Third place needs two real semifinals, i.e. at least 4 teams.
    static func supportsThirdPlace(teamCount: Int) -> Bool { teamCount >= 4 }

    static func bracketSize(for teamCount: Int) -> Int {
        var size = 1
        while size < teamCount { size *= 2 }
        return size
    }

    static func byeCount(for teamCount: Int) -> Int {
        teamCount < 2 ? 0 : bracketSize(for: teamCount) - teamCount
    }

    /// Standard seeding order, e.g. size 8 → [1, 8, 4, 5, 2, 7, 3, 6].
    static func seedPositions(size: Int) -> [Int] {
        var order = [1]
        var current = 1
        while current < size {
            current *= 2
            order = order.flatMap { [$0, current + 1 - $0] }
        }
        return order
    }

    /// Links a played `Match` to a ready bracket match ("start the match").
    static func start(_ bracketMatchID: UUID, withMatch matchID: UUID, in state: inout BracketState) throws {
        try update(bracketMatchID, in: &state) { match in
            guard match.isReady else { throw BracketError.notReady }
            guard match.matchID == nil else { throw BracketError.alreadyStarted }
            match.matchID = matchID
        }
    }

    /// Records (or corrects) the winner and advances them; semifinal losers go to the third-place match.
    static func recordResult(_ bracketMatchID: UUID, winner: UUID, in state: inout BracketState) throws {
        guard let match = state.match(id: bracketMatchID) else { throw BracketError.unknownMatch }
        guard !match.isBye, match.homeTeamID != nil, match.awayTeamID != nil else { throw BracketError.notReady }
        guard match.teamIDs.contains(winner) else { throw BracketError.invalidWinner }

        if let previous = match.winnerTeamID {
            if previous == winner { return }
            guard canChangeResult(of: bracketMatchID, in: state) else { throw BracketError.followingMatchStarted }
            clearAdvancement(of: match, in: &state)
        }

        try update(bracketMatchID, in: &state) { $0.winnerTeamID = winner }
        guard let decided = state.match(id: bracketMatchID) else { return }
        place(winner, from: decided, in: &state)
        if let loser = decided.loserTeamID, isSemifinal(decided, in: state), state.thirdPlace != nil {
            if decided.slot % 2 == 0 {
                state.thirdPlace?.homeTeamID = loser
            } else {
                state.thirdPlace?.awayTeamID = loser
            }
        }
    }

    /// A result can change only while the matches it feeds have not started or finished.
    static func canChangeResult(of bracketMatchID: UUID, in state: BracketState) -> Bool {
        guard let match = state.match(id: bracketMatchID), !match.isBye else { return false }
        return dependents(of: match, in: state).allSatisfy { $0.matchID == nil && $0.winnerTeamID == nil }
    }

    // MARK: - Helpers

    private static func isSemifinal(_ match: BracketMatch, in state: BracketState) -> Bool {
        !match.isThirdPlace && state.rounds.count >= 2 && match.round == state.rounds.count - 2
    }

    private static func nextPosition(of match: BracketMatch, in state: BracketState) -> (round: Int, slot: Int, home: Bool)? {
        guard !match.isThirdPlace, match.round + 1 < state.rounds.count else { return nil }
        return (match.round + 1, match.slot / 2, match.slot % 2 == 0)
    }

    private static func dependents(of match: BracketMatch, in state: BracketState) -> [BracketMatch] {
        var result: [BracketMatch] = []
        if let next = nextPosition(of: match, in: state) {
            result.append(state.rounds[next.round][next.slot])
        }
        if isSemifinal(match, in: state), let third = state.thirdPlace {
            result.append(third)
        }
        return result
    }

    private static func place(_ team: UUID, from match: BracketMatch, in state: inout BracketState) {
        guard let next = nextPosition(of: match, in: state) else { return }
        if next.home {
            state.rounds[next.round][next.slot].homeTeamID = team
        } else {
            state.rounds[next.round][next.slot].awayTeamID = team
        }
    }

    private static func clearAdvancement(of match: BracketMatch, in state: inout BracketState) {
        if let next = nextPosition(of: match, in: state) {
            if next.home {
                state.rounds[next.round][next.slot].homeTeamID = nil
            } else {
                state.rounds[next.round][next.slot].awayTeamID = nil
            }
        }
        if isSemifinal(match, in: state), state.thirdPlace != nil {
            if match.slot % 2 == 0 {
                state.thirdPlace?.homeTeamID = nil
            } else {
                state.thirdPlace?.awayTeamID = nil
            }
        }
    }

    private static func update(_ id: UUID, in state: inout BracketState, _ change: (inout BracketMatch) throws -> Void) throws {
        if state.thirdPlace?.id == id, var third = state.thirdPlace {
            try change(&third)
            state.thirdPlace = third
            return
        }
        for round in state.rounds.indices {
            if let slot = state.rounds[round].firstIndex(where: { $0.id == id }) {
                try change(&state.rounds[round][slot])
                return
            }
        }
        throw BracketError.unknownMatch
    }

    private static func uniqued(_ ids: [UUID]) -> [UUID] {
        var seen = Set<UUID>()
        return ids.filter { seen.insert($0).inserted }
    }
}
