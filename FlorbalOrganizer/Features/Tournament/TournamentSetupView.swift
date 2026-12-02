import SwiftData
import SwiftUI

/// Second step of creating a tournament: team count, balanced split, names, colors, third place.
struct TournamentSetupView: View {
    @Environment(\.modelContext) private var modelContext
    let selectedPlayers: [Player]
    var onCreated: (Tournament) -> Void

    @State private var name = TournamentProgress.defaultName(for: .now)
    @State private var teamCount: Int
    @State private var includeThirdPlace = true
    @State private var model: TeamSetupModel
    @State private var names: [String]
    @State private var colorHexes: [String]

    init(selectedPlayers: [Player], onCreated: @escaping (Tournament) -> Void) {
        self.selectedPlayers = selectedPlayers
        self.onCreated = onCreated
        let maxTeams = TournamentTeam.maxTeamCount(forPlayers: selectedPlayers.count)
        // Default: teams of about 3–4 players.
        let initial = min(maxTeams, max(2, selectedPlayers.count / 4))
        _teamCount = State(initialValue: initial)
        _model = State(initialValue: TeamSetupModel(players: selectedPlayers.map(\.snapshot), teamCount: initial))
        _names = State(initialValue: (0..<8).map(TournamentTeam.defaultName(at:)))
        _colorHexes = State(initialValue: (0..<8).map(TournamentTeam.defaultColor(at:)))
    }

    private var maxTeams: Int { TournamentTeam.maxTeamCount(forPlayers: selectedPlayers.count) }
    private var sizesText: String {
        let sizes = TeamBalancer.teamSizes(playerCount: selectedPlayers.count, teamCount: teamCount)
        let (low, high) = (sizes.min() ?? 0, sizes.max() ?? 0)
        let noun = CzechPlural.form(teamCount, one: "tým", few: "týmy", many: "týmů")
        let players = high == 1 ? "hráči" : "hráčích"
        return low == high ? "\(teamCount) \(noun) po \(low) \(players)" : "\(teamCount) \(noun) po \(low)–\(high) hráčích"
    }
    private var thirdPlacePossible: Bool { BracketEngine.supportsThirdPlace(teamCount: teamCount) }
    private var byes: Int { BracketEngine.byeCount(for: teamCount) }

    var body: some View {
        List {
            Section {
                TextField("Název turnaje", text: $name)
                Stepper(value: $teamCount, in: 2...maxTeams) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Počet týmů: \(teamCount)")
                        Text(sizesText).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Toggle("Zápas o 3. místo", isOn: Binding(
                    get: { includeThirdPlace && thirdPlacePossible },
                    set: { includeThirdPlace = $0 }
                ))
                    .disabled(!thirdPlacePossible)
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    if byes > 0 {
                        Text("Počet týmů není mocnina dvou – \(byes) \(byes == 1 ? "tým postoupí" : "týmy postoupí") volným losem.")
                    }
                    if !thirdPlacePossible {
                        Text("Zápas o 3. místo jde hrát až od 4 týmů.")
                    }
                    Text("Hraje se 3 + brankář na hřišti, ostatní střídají.")
                }
            }

            if model.hasResult {
                Section("Názvy a barvy týmů") {
                    ForEach(0..<teamCount, id: \.self) { index in
                        HStack {
                            Circle().fill(Color(hex: colorHexes[index])).frame(width: 14, height: 14)
                            TextField("Tým \(index + 1)", text: $names[index])
                            ColorPicker(
                                "Barva týmu \(names[index])",
                                selection: Binding(get: { Color(hex: colorHexes[index]) }, set: { colorHexes[index] = $0.hexString }),
                                supportsOpacity: false
                            )
                            .labelsHidden()
                        }
                    }
                }

                // Sized by the model, not the stepper: they differ until the model is rebuilt.
                TeamSplitEditor(
                    model: model,
                    names: Array(names.prefix(model.teamCount)),
                    colors: colorHexes.prefix(model.teamCount).map { Color(hex: $0) },
                    playersByID: Dictionary(uniqueKeysWithValues: selectedPlayers.map { ($0.id, $0) })
                )
            }
        }
        .overlay {
            if model.isBalancing && !model.hasResult {
                ProgressView("Vyvažuji týmy…")
            }
        }
        .navigationTitle("Nový turnaj")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await model.shuffle() }
                } label: {
                    if model.isBalancing && model.hasResult {
                        ProgressView()
                    } else {
                        Label("Zamíchat", systemImage: "shuffle")
                    }
                }
                .disabled(model.isBalancing || !model.hasResult)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                createTournament()
            } label: {
                Label("Vytvořit turnaj", systemImage: "trophy.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!model.hasResult || model.isBalancing)
            .padding()
            .background(.bar)
        }
        .onChange(of: teamCount) { _, newCount in
            // Rebuild the model in the same update as the stepper change,
            // so the editor never renders the old teams with the new team count.
            if model.teamCount != newCount {
                model = TeamSetupModel(players: selectedPlayers.map(\.snapshot), teamCount: newCount)
            }
        }
        .task(id: teamCount) {
            if model.teamCount != teamCount {
                model = TeamSetupModel(players: selectedPlayers.map(\.snapshot), teamCount: teamCount)
            }
            if !model.hasResult {
                await model.balance()
            }
        }
    }

    private func createTournament() {
        let teams = TournamentTeam.make(
            from: model.teams,
            names: Array(names.prefix(model.teamCount)),
            colorHexes: Array(colorHexes.prefix(model.teamCount))
        )
        var rng = SystemRandomNumberGenerator()
        let tournament = TournamentProgress.create(
            name: name,
            teams: teams,
            includeThirdPlace: includeThirdPlace && thirdPlacePossible,
            using: &rng,
            in: modelContext
        )
        onCreated(tournament)
    }
}
