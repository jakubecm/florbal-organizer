import SwiftData
import SwiftUI

/// Match history and entry point for creating a new match.
struct MatchesView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Match.createdAt, order: .reverse) private var matches: [Match]
    @State private var isCreating = false
    @State private var path: [UUID] = []
    @State private var matchToCancel: Match?

    private var openMatches: [Match] { matches.filter { $0.status != .confirmed && $0.tournamentID == nil } }
    private var history: [Match] { matches.filter { $0.status == .confirmed } }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if !openMatches.isEmpty {
                    Section("Rozehrané") {
                        ForEach(openMatches) { match in
                            NavigationLink(value: match.id) {
                                MatchRow(match: match)
                            }
                            .swipeActions {
                                Button("Zrušit", systemImage: "xmark", role: .destructive) {
                                    matchToCancel = match
                                }
                            }
                        }
                    }
                }
                Section("Historie") {
                    if history.isEmpty {
                        Text("Zatím žádný uložený zápas.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(history) { match in
                        NavigationLink(value: match.id) {
                            MatchRow(match: match)
                        }
                    }
                }
            }
            .navigationTitle("Zápasy")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Nový zápas", systemImage: "plus") { isCreating = true }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                if let match = matches.first(where: { $0.id == id }) {
                    if match.status == .live {
                        LiveMatchView(match: match, context: modelContext)
                    } else {
                        MatchDetailPlaceholder(match: match)
                    }
                }
            }
            .sheet(isPresented: $isCreating) {
                NavigationStack {
                    ParticipantPickerView { selected in
                        MatchSetupView(selectedPlayers: selected) { match in
                            isCreating = false
                            path = [match.id]
                        }
                    }
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Zrušit") { isCreating = false }
                        }
                    }
                }
            }
            .confirmationDialog(
                "Zrušit rozehraný zápas?",
                isPresented: Binding(get: { matchToCancel != nil }, set: { if !$0 { matchToCancel = nil } }),
                titleVisibility: .visible
            ) {
                Button("Zrušit zápas", role: .destructive) {
                    if let matchToCancel { modelContext.delete(matchToCancel) }
                    matchToCancel = nil
                }
            } message: {
                Text("Zápas i jeho góly se smažou a nezapočítají do statistik.")
            }
        }
    }
}

struct MatchRow: View {
    let match: Match

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                teamLine(0)
                teamLine(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(match.createdAt, format: .dateTime.day().month().hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if match.status == .live {
                    Label("Probíhá", systemImage: "dot.radiowaves.left.and.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.green)
                } else if match.status == .finished {
                    Text("Neuložený")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                }
            }
        }
    }

    private func teamLine(_ index: Int) -> some View {
        HStack(spacing: 8) {
            Circle().fill(Color(hex: match.teamColorHexes[safe: index] ?? "#888888")).frame(width: 10, height: 10)
            Text(match.teamNames[safe: index] ?? "Tým \(index + 1)")
            Spacer(minLength: 8)
            Text("\(match.score(ofTeam: index))")
                .font(.headline.monospacedDigit())
        }
    }
}

/// Temporary detail of a finished match until the summary screen (step 8).
struct MatchDetailPlaceholder: View {
    let match: Match

    var body: some View {
        ContentUnavailableView(
            "\(match.teamNames.first ?? "") vs \(match.teamNames.last ?? "")",
            systemImage: "sportscourt",
            description: Text("Skóre \(match.score(ofTeam: 0)):\(match.score(ofTeam: 1)). Souhrn zápasu přijde v dalším kroku.")
        )
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
