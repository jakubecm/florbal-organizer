import SwiftData
import SwiftUI

/// Summary of a finished or confirmed match: score, scorers, line-ups, and "Uložit do statistik".
struct MatchSummaryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query private var players: [Player]

    let match: Match
    @State private var confirmDiscard = false

    private var record: MatchRecord { match.record }
    private var playersByID: [UUID: Player] { Dictionary(uniqueKeysWithValues: players.map { ($0.id, $0) }) }
    private var isConfirmed: Bool { match.status == .confirmed }
    private var isTournamentMatch: Bool { match.tournamentID != nil }
    private var needsAdvancingChoice: Bool { isTournamentMatch && record.outcome == .draw }

    var body: some View {
        List {
            Section {
                header
            }

            if needsAdvancingChoice {
                Section {
                    Picker("Postupuje", selection: Binding(
                        get: { match.winnerOverrideIndex ?? -1 },
                        set: { match.winnerOverrideIndex = $0 >= 0 ? $0 : nil; try? modelContext.save() }
                    )) {
                        ForEach(0..<2, id: \.self) { team in
                            Text(teamName(team)).tag(team)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(isConfirmed)
                } header: {
                    Text("Kdo postupuje?")
                } footer: {
                    Text(isConfirmed
                        ? "Zápas skončil remízou, postoupili \(teamName(match.winnerOverrideIndex ?? 0))."
                        : "Zápas skončil remízou. Vyber tým, který postupuje (např. po nájezdech). Ve statistikách zůstane remíza.")
                }
            }

            Section("Góly") {
                if match.orderedGoals.isEmpty {
                    Text("Bez gólů").foregroundStyle(.secondary)
                }
                ForEach(match.orderedGoals) { goal in
                    GoalRow(goal: goal, teamColor: teamColor(goal.teamIndex), playersByID: playersByID)
                }
            }

            ForEach(0..<2, id: \.self) { team in
                Section {
                    let lines = record.scorerLines(team: team)
                    if lines.isEmpty {
                        Text("Bez kanadských bodů").foregroundStyle(.secondary)
                    }
                    ForEach(lines, id: \.self) { line in
                        HStack {
                            Text(name(line.playerID))
                                .foregroundStyle(line.playerID == nil ? .secondary : .primary)
                            Spacer()
                            Text(pointsText(line))
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    DisclosureGroup("Sestava (\(match.playerIDs(inTeam: team).count))") {
                        ForEach(lineup(team), id: \.playerID) { participant in
                            HStack(spacing: 8) {
                                Text(name(participant.playerID))
                                if participant.isGoalie {
                                    Image(systemName: "hand.raised.fill")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .accessibilityLabel("brankář")
                                }
                            }
                        }
                    }
                } header: {
                    HStack(spacing: 6) {
                        Circle().fill(teamColor(team)).frame(width: 10, height: 10)
                        Text(teamName(team)).textCase(nil)
                    }
                }
            }
        }
        .navigationTitle("Souhrn zápasu")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("Další akce", systemImage: "ellipsis") {
                    if !isConfirmed {
                        Button("Pokračovat v zápase", systemImage: "play.fill") {
                            withAnimation { MatchLifecycle.reopen(match, in: modelContext) }
                        }
                    }
                    // A confirmed tournament match is part of the bracket and cannot be deleted.
                    if !(isConfirmed && isTournamentMatch) {
                        Button(isConfirmed ? "Smazat zápas" : "Zahodit zápas", systemImage: "trash", role: .destructive) {
                            confirmDiscard = true
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !isConfirmed {
                Button {
                    withAnimation { MatchLifecycle.confirm(match, in: modelContext) }
                    // Back to the bracket, where the winner has just advanced.
                    if isTournamentMatch { dismiss() }
                } label: {
                    Label(isTournamentMatch ? "Uložit a posunout pavouka" : "Uložit do statistik", systemImage: "checkmark.circle.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .disabled(!MatchLifecycle.canConfirm(match))
                .controlSize(.large)
                .padding()
                .background(.bar)
            }
        }
        .confirmationDialog(
            isConfirmed ? "Smazat uložený zápas?" : "Zahodit zápas?",
            isPresented: $confirmDiscard,
            titleVisibility: .visible
        ) {
            Button(isConfirmed ? "Smazat" : "Zahodit", role: .destructive) {
                dismiss()
                MatchLifecycle.discard(match, in: modelContext)
            }
        } message: {
            Text(isConfirmed
                ? "Zápas zmizí z historie i ze statistik hráčů."
                : isTournamentMatch ? "Zápas se nezapočítá a v pavouku půjde odehrát znovu." : "Zápas se nezapočítá do statistik a nepůjde obnovit.")
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 12) {
            HStack(alignment: .top) {
                teamColumn(0)
                Text("\(record.score(ofTeam: 0)) : \(record.score(ofTeam: 1))")
                    .font(.system(size: 48, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .layoutPriority(1)
                teamColumn(1)
            }
            Text(resultText)
                .font(.headline)
            if isTournamentMatch {
                Label("Turnajový zápas", systemImage: "trophy")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 16) {
                Label(match.createdAt.formatted(.dateTime.day().month().year().hour().minute()), systemImage: "calendar")
                Label(MatchClock.format(match.accumulatedSeconds), systemImage: "stopwatch")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            if isConfirmed {
                Label("Uloženo do statistik", systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.green)
            } else {
                Label("Zatím neuloženo do statistik", systemImage: "exclamationmark.circle")
                    .font(.subheadline)
                    .foregroundStyle(.orange)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private func teamColumn(_ team: Int) -> some View {
        VStack(spacing: 6) {
            Circle().fill(teamColor(team)).frame(width: 18, height: 18)
            Text(teamName(team))
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity)
    }

    private var resultText: String {
        switch record.outcome {
        case .win(let team): "Vyhráli \(teamName(team))"
        case .draw: "Remíza"
        }
    }

    // MARK: Helpers

    private func lineup(_ team: Int) -> [MatchParticipant] {
        match.participants
            .filter { $0.teamIndex == team }
            .sorted { ($0.isGoalie ? 0 : 1, name($0.playerID)) < ($1.isGoalie ? 0 : 1, name($1.playerID)) }
    }

    private func name(_ id: UUID?) -> String {
        guard let id else { return "Neznámý střelec" }
        return playersByID[id]?.name ?? "Smazaný hráč"
    }

    private func pointsText(_ line: ScorerLine) -> String {
        var parts: [String] = []
        if line.goals > 0 { parts.append("\(line.goals) G") }
        if line.assists > 0 { parts.append("\(line.assists) A") }
        return parts.joined(separator: " · ")
    }

    private func teamName(_ index: Int) -> String { match.teamNames[safe: index] ?? "Tým \(index + 1)" }
    private func teamColor(_ index: Int) -> Color { Color(hex: match.teamColorHexes[safe: index] ?? "#888888") }
}
