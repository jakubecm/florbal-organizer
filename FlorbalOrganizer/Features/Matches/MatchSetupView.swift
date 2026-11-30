import SwiftData
import SwiftUI

/// Second step of creating a match: automatic split into two teams with manual tweaks.
struct MatchSetupView: View {
    @Environment(\.modelContext) private var modelContext
    let selectedPlayers: [Player]
    var onStarted: (Match) -> Void

    @State private var model: TeamSetupModel
    private let names = TeamSettings.names()
    private let colorHexes = TeamSettings.colors()

    init(selectedPlayers: [Player], onStarted: @escaping (Match) -> Void) {
        self.selectedPlayers = selectedPlayers
        self.onStarted = onStarted
        _model = State(initialValue: TeamSetupModel(players: selectedPlayers.map(\.snapshot), teamCount: 2))
    }

    var body: some View {
        List {
            if model.hasResult {
                TeamSplitEditor(
                    model: model,
                    names: names,
                    colors: colorHexes.map { Color(hex: $0) },
                    playersByID: Dictionary(uniqueKeysWithValues: selectedPlayers.map { ($0.id, $0) })
                )
            }
        }
        .overlay {
            if model.isBalancing && !model.hasResult {
                ProgressView("Vyvažuji týmy…")
            }
        }
        .navigationTitle("Týmy")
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
                startMatch()
            } label: {
                Label("Začít zápas", systemImage: "play.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!model.hasResult || model.isBalancing)
            .padding()
            .background(.bar)
        }
        .task {
            if !model.hasResult {
                await model.balance()
            }
        }
    }

    private func startMatch() {
        let match = Match(teams: model.teams, names: names, colorHexes: colorHexes)
        modelContext.insert(match)
        try? modelContext.save()
        onStarted(match)
    }
}
