import SwiftUI

/// List sections showing the balanced teams, their strength and manual move actions.
/// Shared by match setup and tournament setup.
struct TeamSplitEditor: View {
    let model: TeamSetupModel
    let names: [String]
    let colors: [Color]
    /// Roster players for avatars, keyed by ID.
    let playersByID: [UUID: Player]

    var body: some View {
        if model.teamCount == 2, model.teams.count == 2 {
            Section {
                StrengthComparisonView(
                    left: model.teams[0].strength,
                    right: model.teams[1].strength,
                    leftColor: color(0),
                    rightColor: color(1)
                )
                .padding(.vertical, 4)
            } header: {
                HStack {
                    teamLabel(0)
                    Spacer()
                    teamLabel(1)
                }
            }
        }

        if !warnings.isEmpty {
            Section {
                ForEach(warnings, id: \.self) { warning in
                    Label(warning, systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .font(.subheadline)
                }
            }
        }

        ForEach(model.teams.indices, id: \.self) { index in
            Section {
                let team = model.teams[index]
                if team.members.isEmpty {
                    Text("Bez hráčů").foregroundStyle(.secondary)
                }
                if let goalie = team.goalie {
                    playerRow(goalie, teamIndex: index, isGoalie: true)
                }
                ForEach(team.fieldPlayers) { player in
                    playerRow(player, teamIndex: index, isGoalie: false)
                }
            } header: {
                HStack {
                    teamLabel(index)
                    Spacer()
                    Text("\(CzechPlural.players(model.teams[index].size)) · síla \(model.teams[index].strength.total)")
                        .textCase(nil)
                }
            }
        }
    }

    private var warnings: [String] {
        var result: [String] = []
        for (index, team) in model.teams.enumerated() where team.goalie == nil && !team.members.isEmpty {
            result.append("\(name(index)) nemá brankáře.")
        }
        if model.teams.sizeSpread > 1 {
            result.append("Týmy se liší o \(model.teams.sizeSpread) hráče.")
        }
        return result
    }

    /// Name and color lookups never trap: the parent may briefly pass fewer names than teams.
    private func name(_ index: Int) -> String {
        names.indices.contains(index) ? names[index] : "Tým \(index + 1)"
    }

    private func color(_ index: Int) -> Color {
        colors.indices.contains(index) ? colors[index] : .secondary
    }

    private func teamLabel(_ index: Int) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color(index)).frame(width: 10, height: 10)
            Text(name(index)).font(.subheadline.weight(.semibold)).textCase(nil)
        }
    }

    private func playerRow(_ player: PlayerSnapshot, teamIndex: Int, isGoalie: Bool) -> some View {
        Menu {
            ForEach(model.teams.indices.filter { $0 != teamIndex }, id: \.self) { target in
                Button("Přesunout do \(name(target))", systemImage: "arrow.left.arrow.right") {
                    withAnimation { model.move(player.id, to: target) }
                }
            }
            if isGoalie {
                Button("Do pole", systemImage: "figure.hockey") {
                    withAnimation { model.moveGoalieToField(player.id) }
                }
            } else if player.role.canPlayGoal {
                Button("Do brány", systemImage: "hand.raised.fill") {
                    withAnimation { model.makeGoalie(player.id) }
                }
            }
        } label: {
            HStack(spacing: 12) {
                if let roster = playersByID[player.id] {
                    AvatarView(player: roster, size: 36)
                } else {
                    InitialsAvatar(name: player.name, colorSeed: player.id, size: 36)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.name).foregroundStyle(.primary)
                    if isGoalie {
                        HStack(spacing: 4) {
                            Image(systemName: "hand.raised.fill")
                            Text("Brankář")
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if isGoalie {
                    Text("–").foregroundStyle(.secondary)
                } else {
                    Text("\(player.skills.total)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .tint(.primary)
        .accessibilityHint("Klepnutím přesuneš hráče")
    }
}
