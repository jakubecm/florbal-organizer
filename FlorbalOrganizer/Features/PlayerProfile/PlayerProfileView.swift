import SwiftData
import SwiftUI

/// Player profile: avatar, role, skills and statistics from confirmed matches.
struct PlayerProfileView: View {
    let player: Player
    @Query(filter: #Predicate<Match> { $0.statusRaw == "confirmed" }) private var matches: [Match]
    @Query private var players: [Player]
    @State private var isEditing = false

    private var records: [MatchRecord] { matches.map(\.record) }

    private var line: PlayerStatLine {
        StatsCalculator.lines(from: records, playerIDs: [player.id])[player.id] ?? PlayerStatLine(playerID: player.id)
    }

    var body: some View {
        if player.isDeleted || player.modelContext == nil {
            ContentUnavailableView("Hráč neexistuje", systemImage: "person.slash")
        } else {
            content
        }
    }

    private var content: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    AvatarView(player: player, size: 112)
                    Text(player.name)
                        .font(.title2.bold())
                    HStack(spacing: 6) {
                        Image(systemName: player.role.systemImage)
                        Text(player.role.displayName)
                        if player.isArchived {
                            Text("· archivovaný")
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .listRowBackground(Color.clear)

            Section("Statistiky") {
                let line = line
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 12) {
                    StatTile(title: "Zápasy", value: "\(line.games)")
                    StatTile(title: "V / R / P", value: "\(line.wins)/\(line.draws)/\(line.losses)")
                    StatTile(title: "Body na zápas", value: line.pointsPerGame.formatted(.number.precision(.fractionLength(2))))
                    StatTile(title: "Góly", value: "\(line.goals)")
                    StatTile(title: "Asistence", value: "\(line.assists)")
                    StatTile(title: "Body", value: "\(line.points)", emphasized: true)
                }
                .padding(.vertical, 6)
            }

            ChemistrySection(
                playerID: player.id,
                records: records,
                playersByID: Dictionary(uniqueKeysWithValues: players.map { ($0.id, $0) })
            )

            Section("Schopnosti") {
                ForEach(Skill.allCases) { skill in
                    HStack {
                        Label(skill.displayName, systemImage: skill.systemImage)
                        Spacer()
                        SkillDotsView(value: .constant(player.skills[skill]), dotSize: 12)
                    }
                    .accessibilityElement(children: .combine)
                }
                HStack {
                    Text("Celkem").foregroundStyle(.secondary)
                    Spacer()
                    Text("\(player.skills.total) z \(SkillRatings.maxTotal)").monospacedDigit()
                }
            }
        }
        .navigationTitle(player.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Upravit") { isEditing = true }
            }
        }
        .sheet(isPresented: $isEditing) {
            PlayerEditView(player: player)
        }
    }
}

struct StatTile: View {
    let title: String
    let value: String
    var emphasized = false

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(emphasized ? .title2.bold() : .title3.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(emphasized ? Color.accentColor : .primary)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .combine)
    }
}
