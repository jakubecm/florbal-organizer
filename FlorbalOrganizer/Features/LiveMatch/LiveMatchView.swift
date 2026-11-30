import SwiftData
import SwiftUI
import UIKit

/// Running match: stopwatch, big score, "Gól" per team, goal list with undo/edit/delete.
/// Shared by regular and tournament matches.
struct LiveMatchView: View {
    @State private var model: LiveMatchModel
    @Query private var players: [Player]

    @State private var newGoalTeam: Int?
    @State private var editedGoal: Goal?
    @State private var confirmUndo = false
    @State private var confirmFinish = false

    init(match: Match, context: ModelContext) {
        _model = State(initialValue: LiveMatchModel(match: match, context: context))
    }

    private var match: Match { model.match }
    private var playersByID: [UUID: Player] { Dictionary(uniqueKeysWithValues: players.map { ($0.id, $0) }) }

    var body: some View {
        VStack(spacing: 16) {
            clock
            scoreboard
            goalButtons
            goalList
        }
        .padding(.top, 8)
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Zápas")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Vrátit poslední gól", systemImage: "arrow.uturn.backward") {
                    confirmUndo = true
                }
                .disabled(!model.canUndo)
            }
            ToolbarSpacer(.fixed, placement: .primaryAction)
            ToolbarItem(placement: .primaryAction) {
                Button("Ukončit") { confirmFinish = true }
                    .fontWeight(.semibold)
            }
        }
        .confirmationDialog(
            "Ukončit zápas za stavu \(model.score(0)):\(model.score(1))?",
            isPresented: $confirmFinish,
            titleVisibility: .visible
        ) {
            Button("Ukončit zápas", role: .destructive) {
                withAnimation { model.finish() }
            }
        } message: {
            Text("Čas se zastaví a zobrazí se souhrn. Do statistik se zápas započítá až po uložení.")
        }
        .confirmationDialog(undoTitle, isPresented: $confirmUndo, titleVisibility: .visible) {
            Button("Vrátit gól", role: .destructive) {
                withAnimation { model.undoLastGoal() }
            }
        }
        .sheet(item: Binding(get: { newGoalTeam.map(TeamSelection.init) }, set: { newGoalTeam = $0?.index })) { selection in
            GoalEditorView(
                teamName: teamName(selection.index),
                teamColor: teamColor(selection.index),
                players: teamPlayers(selection.index),
                minute: model.currentMinute(),
                isNew: true
            ) { draft, minute in
                withAnimation { _ = model.addGoal(team: selection.index, draft: draft, minute: minute) }
            }
        }
        .sheet(item: $editedGoal) { goal in
            GoalEditorView(
                teamName: teamName(goal.teamIndex),
                teamColor: teamColor(goal.teamIndex),
                players: teamPlayers(goal.teamIndex),
                draft: GoalDraft(scorerID: goal.scorerID, assistID: goal.assistID),
                minute: goal.minute,
                isNew: false,
                onSave: { draft, minute in model.update(goal, draft: draft, minute: minute) },
                onDelete: { withAnimation { model.delete(goal) } }
            )
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    // MARK: Sections

    private var clock: some View {
        HStack(spacing: 16) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(MatchClock.format(model.elapsed(at: context.date)))
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(model.isRunning ? .primary : .secondary)
                    .contentTransition(.numericText())
            }
            Button {
                model.toggleClock()
            } label: {
                Image(systemName: model.isRunning ? "pause.fill" : "play.fill")
                    .font(.title2)
                    .frame(width: 52, height: 52)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.circle)
            .accessibilityLabel(model.isRunning ? "Pozastavit čas" : "Spustit čas")
        }
    }

    private var scoreboard: some View {
        HStack(alignment: .center, spacing: 8) {
            teamScore(0)
            Text(":")
                .font(.system(size: 64, weight: .bold, design: .rounded))
                .foregroundStyle(.secondary)
            teamScore(1)
        }
        .padding(.horizontal)
    }

    private func teamScore(_ index: Int) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(teamColor(index)).frame(width: 12, height: 12)
                Text(teamName(index))
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Text("\(model.score(index))")
                .font(.system(size: 96, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var goalButtons: some View {
        HStack(spacing: 12) {
            ForEach(0..<2, id: \.self) { index in
                Button {
                    newGoalTeam = index
                } label: {
                    Label("Gól", systemImage: "plus.circle.fill")
                        .font(.title2.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 64)
                        .foregroundStyle(teamColor(index).contrastingText)
                        .background(teamColor(index), in: RoundedRectangle(cornerRadius: 18))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Gól \(teamName(index))")
            }
        }
        .padding(.horizontal)
    }

    private var goalList: some View {
        List {
            Section {
                if model.goals.isEmpty {
                    Text("Zatím bez gólů.").foregroundStyle(.secondary)
                }
                ForEach(model.goals.reversed()) { goal in
                    Button {
                        editedGoal = goal
                    } label: {
                        GoalRow(goal: goal, teamColor: teamColor(goal.teamIndex), playersByID: playersByID)
                    }
                    .tint(.primary)
                    .swipeActions {
                        Button("Smazat", systemImage: "trash", role: .destructive) {
                            withAnimation { model.delete(goal) }
                        }
                    }
                }
            } header: {
                Text("Góly")
            } footer: {
                if !model.goals.isEmpty {
                    Text("Klepnutím gól upravíš, tažením doleva smažeš.")
                }
            }
        }
        .scrollContentBackground(.hidden)
    }

    // MARK: Helpers

    private var undoTitle: String {
        guard let last = model.goals.last else { return "Vrátit poslední gól?" }
        return "Vrátit poslední gól (\(teamName(last.teamIndex)), \(last.minute). min)?"
    }

    private func teamName(_ index: Int) -> String { match.teamNames[safe: index] ?? "Tým \(index + 1)" }
    private func teamColor(_ index: Int) -> Color { Color(hex: match.teamColorHexes[safe: index] ?? "#888888") }

    private func teamPlayers(_ index: Int) -> [Player] {
        let goalies = Set(match.participants.filter { $0.teamIndex == index && $0.isGoalie }.map(\.playerID))
        return model.playerIDs(inTeam: index)
            .compactMap { playersByID[$0] }
            .sorted { (goalies.contains($0.id) ? 1 : 0, $0.name) < (goalies.contains($1.id) ? 1 : 0, $1.name) }
    }

    private struct TeamSelection: Identifiable {
        let index: Int
        var id: Int { index }
    }
}

struct GoalRow: View {
    let goal: Goal
    let teamColor: Color
    let playersByID: [UUID: Player]

    var body: some View {
        HStack(spacing: 12) {
            Text("\(goal.minute).")
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 40, alignment: .trailing)
            RoundedRectangle(cornerRadius: 2).fill(teamColor).frame(width: 4, height: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(name(goal.scorerID) ?? "Neznámý střelec")
                    .font(.body.weight(.medium))
                    .foregroundStyle(goal.scorerID == nil ? .secondary : .primary)
                if let assist = name(goal.assistID) {
                    Text("asistence \(assist)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
        }
    }

    private func name(_ id: UUID?) -> String? {
        guard let id else { return nil }
        return playersByID[id]?.name ?? "Smazaný hráč"
    }
}
