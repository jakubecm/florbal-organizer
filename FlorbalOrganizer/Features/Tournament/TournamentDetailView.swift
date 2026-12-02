import SwiftData
import SwiftUI

/// Opens a tournament by ID with its own query, so the detail disappears in the same update
/// in which the tournament is deleted (a captured model reference would crash when read).
struct TournamentDestinationView: View {
    @Query private var tournaments: [Tournament]
    @Binding var path: [TournamentRoute]

    init(tournamentID: UUID, path: Binding<[TournamentRoute]>) {
        _tournaments = Query(filter: #Predicate<Tournament> { $0.id == tournamentID })
        _path = path
    }

    var body: some View {
        if let tournament = tournaments.first, !tournament.isDeleted {
            TournamentDetailView(tournament: tournament, path: $path)
        } else {
            ContentUnavailableView("Turnaj neexistuje", systemImage: "trophy")
        }
    }
}

/// Tournament detail: next matches, the bracket, placings and teams.
struct TournamentDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let tournament: Tournament
    @Binding var path: [TournamentRoute]

    @Query private var matches: [Match]
    @Query private var players: [Player]
    @State private var alert: DetailAlert?
    @State private var confirmDelete = false

    /// One alert for the whole screen (several dialogs on one view would clash).
    private enum DetailAlert: Identifiable {
        case start(BracketMatch)
        case error(String)

        var id: String {
            switch self {
            case .start(let match): "start-\(match.id)"
            case .error(let message): "error-\(message)"
            }
        }
    }

    init(tournament: Tournament, path: Binding<[TournamentRoute]>) {
        self.tournament = tournament
        _path = path
        let tournamentID = tournament.id
        _matches = Query(filter: #Predicate<Match> { $0.tournamentID == tournamentID })
    }

    private var bracket: BracketState { tournament.bracket }
    private var matchesByID: [UUID: Match] { Dictionary(uniqueKeysWithValues: matches.map { ($0.id, $0) }) }
    private var playersByID: [UUID: Player] { Dictionary(uniqueKeysWithValues: players.map { ($0.id, $0) }) }

    /// Started but not yet confirmed matches.
    private var inProgress: [BracketMatch] {
        bracket.allMatches.filter { $0.matchID != nil && !$0.isFinished }
    }

    var body: some View {
        // A tournament deleted elsewhere (e.g. "Smazat všechna data" on another tab) must not be read.
        if tournament.isDeleted || tournament.modelContext == nil {
            ContentUnavailableView("Turnaj neexistuje", systemImage: "trophy")
        } else {
            content
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if tournament.status == .finished {
                    podium
                } else {
                    upcoming
                }

                VStack(alignment: .leading, spacing: 8) {
                    sectionTitle("Pavouk")
                        .padding(.horizontal)
                    BracketView(bracket: bracket, tournament: tournament, matchesByID: matchesByID) { match in
                        select(match)
                    }
                }

                teams
            }
            .padding(.vertical)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(tournament.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("Další akce", systemImage: "ellipsis") {
                    Button("Smazat turnaj", systemImage: "trash", role: .destructive) {
                        confirmDelete = true
                    }
                }
            }
        }
        .confirmationDialog("Smazat turnaj?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Smazat turnaj", role: .destructive) {
                dismiss()
                TournamentProgress.delete(tournament, in: modelContext)
            }
        } message: {
            Text("Pavouk a rozehrané zápasy se smažou. Uložené zápasy zůstanou ve statistikách.")
        }
        .alert(alertTitle, isPresented: Binding(get: { alert != nil }, set: { if !$0 { alert = nil } }), presenting: alert) { item in
            switch item {
            case .start(let match):
                Button("Začít zápas") { start(match) }
                Button("Zrušit", role: .cancel) {}
            case .error:
                Button("OK", role: .cancel) {}
            }
        } message: { item in
            if case .error(let message) = item {
                Text(message)
            }
        }
    }

    // MARK: Sections

    @ViewBuilder
    private var upcoming: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("Na řadě")
            if inProgress.isEmpty && bracket.playableMatches.isEmpty {
                Text("Čeká se na dohrání předchozích zápasů.")
                    .foregroundStyle(.secondary)
            }
            ForEach(inProgress) { match in
                upcomingRow(match, title: "Pokračovat", systemImage: "play.circle.fill")
            }
            ForEach(bracket.playableMatches.filter { $0.matchID == nil }) { match in
                upcomingRow(match, title: "Hrát", systemImage: "play.fill")
            }
        }
        .padding(.horizontal)
    }

    private func upcomingRow(_ match: BracketMatch, title: String, systemImage: String) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(match.isThirdPlace ? "O 3. místo" : bracket.roundName(match.round))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    teamLabel(match.homeTeamID)
                    Text("vs").font(.caption).foregroundStyle(.secondary)
                    teamLabel(match.awayTeamID)
                }
            }
            Spacer()
            Button(title, systemImage: systemImage) { select(match) }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
        }
        .padding(12)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private var podium: some View {
        VStack(spacing: 12) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 44))
                .foregroundStyle(.yellow)
            if let champion = tournament.team(id: bracket.champion) {
                TeamLogoView(team: champion, size: 72)
                Text(champion.name).font(.title.bold())
                Text("Vítěz turnaje").foregroundStyle(.secondary)
            }
            HStack(spacing: 24) {
                if let second = tournament.team(id: bracket.runnerUp) {
                    placing("2.", second)
                }
                if let third = tournament.team(id: bracket.thirdPlaceTeam) {
                    placing("3.", third)
                }
            }
            if let finishedAt = tournament.finishedAt {
                Text("Dohráno \(finishedAt.formatted(.dateTime.day().month().year()))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal)
    }

    private func placing(_ rank: String, _ team: TournamentTeam) -> some View {
        HStack(spacing: 6) {
            Text(rank).font(.headline).foregroundStyle(.secondary)
            TeamLogoView(team: team, size: 28)
            Text(team.name).font(.subheadline.weight(.medium))
        }
    }

    private var teams: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("Týmy")
            ForEach(tournament.teams) { team in
                HStack(alignment: .top, spacing: 12) {
                    TeamLogoView(team: team, size: 40)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(team.name).font(.headline)
                        Text(team.playerIDs.map { id in
                            let name = playersByID[id]?.name ?? "?"
                            return id == team.goalieID ? "\(name) (B)" : name
                        }.joined(separator: ", "))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(.horizontal)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text).font(.title3.bold())
    }

    private func teamLabel(_ id: UUID?) -> some View {
        HStack(spacing: 4) {
            if let team = tournament.team(id: id) {
                TeamLogoView(team: team, size: 20)
                Text(team.name).font(.subheadline.weight(.medium)).lineLimit(1)
            }
        }
    }

    // MARK: Actions

    private var alertTitle: String {
        switch alert {
        case .start(let match):
            guard let home = tournament.team(id: match.homeTeamID),
                  let away = tournament.team(id: match.awayTeamID) else { return "Začít zápas?" }
            return "Začít zápas \(home.name) – \(away.name)?"
        case .error:
            return "Zápas nejde začít"
        case nil:
            return ""
        }
    }

    private func select(_ match: BracketMatch) {
        if let matchID = match.matchID {
            path.append(.match(matchID))
        } else if match.isReady, tournament.status == .active {
            alert = .start(match)
        }
    }

    private func start(_ bracketMatch: BracketMatch) {
        do {
            let match = try TournamentProgress.startMatch(bracketMatch.id, in: tournament, context: modelContext)
            path.append(.match(match.id))
        } catch {
            alert = .error("Zápas ještě nemá oba týmy nebo už běží.")
        }
    }
}
