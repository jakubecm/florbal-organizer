import SwiftUI

/// "Chemie" part of the player profile: assist partners and best teammates.
struct ChemistrySection: View {
    let playerID: UUID
    let records: [MatchRecord]
    let playersByID: [UUID: Player]

    var body: some View {
        let assisters = ChemistryCalculator.topAssisters(to: playerID, in: records)
        let assisted = ChemistryCalculator.topScorersAssisted(by: playerID, in: records)
        let teammates = ChemistryCalculator.bestTeammates(of: playerID, in: records)

        Section {
            if assisters.isEmpty {
                emptyRow("Zatím žádná asistence na góly tohoto hráče.")
            }
            ForEach(assisters, id: \.partnerID) { entry in
                partnerRow(entry.partnerID, detail: times(entry.count))
            }
        } header: {
            Label("Kdo nahrává na góly", systemImage: "arrow.down.right.circle")
        }

        Section {
            if assisted.isEmpty {
                emptyRow("Zatím žádná asistence.")
            }
            ForEach(assisted, id: \.partnerID) { entry in
                partnerRow(entry.partnerID, detail: times(entry.count))
            }
        } header: {
            Label("Komu nahrává na góly", systemImage: "arrow.up.right.circle")
        }

        Section {
            if teammates.isEmpty {
                emptyRow("Zatím žádný spoluhráč s aspoň \(ChemistryCalculator.defaultMinimumGames) společnými zápasy.")
            }
            ForEach(teammates, id: \.partnerID) { entry in
                partnerRow(
                    entry.partnerID,
                    detail: "\(entry.winRate.formatted(.percent.precision(.fractionLength(0)))) · \(entry.wins) z \(entry.games)"
                )
            }
        } header: {
            Label("Nejlepší spoluhráči", systemImage: "person.2")
        } footer: {
            Text("Procento výher ve stejném týmu, aspoň \(ChemistryCalculator.defaultMinimumGames) společné zápasy.")
        }
    }

    private func partnerRow(_ id: UUID, detail: String) -> some View {
        NavigationLink(value: id) {
            HStack(spacing: 12) {
                if let player = playersByID[id] {
                    AvatarView(player: player, size: 32)
                }
                Text(playersByID[id]?.name ?? "Smazaný hráč")
                Spacer()
                Text(detail)
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .disabled(playersByID[id] == nil)
    }

    private func emptyRow(_ text: String) -> some View {
        Text(text).foregroundStyle(.secondary).font(.subheadline)
    }

    private func times(_ count: Int) -> String {
        "\(count)×"
    }
}
