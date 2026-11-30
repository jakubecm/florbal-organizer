import SwiftData
import SwiftUI

enum TournamentRoute: Hashable {
    case tournament(UUID)
    case match(UUID)
}

/// Tournament tab: the active tournament, creation of a new one and finished tournaments.
struct TournamentView: View {
    @Query(sort: \Tournament.createdAt, order: .reverse) private var tournaments: [Tournament]
    @State private var path: [TournamentRoute] = []
    @State private var isCreating = false

    private var active: [Tournament] { tournaments.filter { $0.status == .active } }
    private var finished: [Tournament] { tournaments.filter { $0.status == .finished } }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if tournaments.isEmpty {
                    ContentUnavailableView {
                        Label("Žádný turnaj", systemImage: "trophy")
                    } description: {
                        Text("Rozděl hráče do více vyrovnaných týmů a odehrajte vyřazovací pavouk.")
                    } actions: {
                        Button("Nový turnaj") { isCreating = true }
                            .buttonStyle(.borderedProminent)
                    }
                    .listRowBackground(Color.clear)
                }

                if !active.isEmpty {
                    Section("Probíhá") {
                        ForEach(active) { tournament in
                            NavigationLink(value: TournamentRoute.tournament(tournament.id)) {
                                TournamentRow(tournament: tournament)
                            }
                        }
                    }
                }

                if !finished.isEmpty {
                    Section("Historie") {
                        ForEach(finished) { tournament in
                            NavigationLink(value: TournamentRoute.tournament(tournament.id)) {
                                TournamentRow(tournament: tournament)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Turnaj")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Nový turnaj", systemImage: "plus") { isCreating = true }
                }
            }
            .navigationDestination(for: TournamentRoute.self) { route in
                switch route {
                case .tournament(let id):
                    if let tournament = tournaments.first(where: { $0.id == id }) {
                        TournamentDetailView(tournament: tournament, path: $path)
                    }
                case .match(let id):
                    MatchDestinationView(matchID: id)
                }
            }
            .sheet(isPresented: $isCreating) {
                NavigationStack {
                    ParticipantPickerView(minimum: 4, continueTitle: "Rozdělit do týmů") { selected in
                        TournamentSetupView(selectedPlayers: selected) { tournament in
                            isCreating = false
                            path = [.tournament(tournament.id)]
                        }
                    }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Zrušit") { isCreating = false }
                        }
                    }
                }
            }
        }
    }
}

struct TournamentRow: View {
    let tournament: Tournament

    var body: some View {
        HStack(spacing: 12) {
            if let winner = tournament.team(id: tournament.winnerTeamID) {
                TeamLogoView(team: winner, size: 40)
            } else {
                Image(systemName: "trophy")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(width: 40, height: 40)
                    .background(Color(.tertiarySystemFill), in: Circle())
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(tournament.name).font(.body.weight(.medium))
                Group {
                    if let winner = tournament.team(id: tournament.winnerTeamID) {
                        Text("Vítěz: \(winner.name)")
                    } else {
                        let bracket = tournament.bracket
                        let played = bracket.allMatches.filter { $0.isFinished && !$0.isBye }.count
                        let total = bracket.allMatches.filter { !$0.isBye }.count
                        Text("\(CzechPlural.teams(tournament.teams.count)) · odehráno \(played) z \(total)")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
}
