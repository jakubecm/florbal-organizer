import SwiftData
import SwiftUI

/// Canadian scoring table of all players, computed from confirmed matches only.
struct StatsView: View {
    @Query(filter: #Predicate<Match> { $0.statusRaw == "confirmed" }) private var matches: [Match]
    @Query private var players: [Player]
    @AppStorage("stats.hideArchived") private var hideArchived = false
    @State private var sortKey: StatSortKey = .points
    @State private var ascending = StatSortKey.points.defaultAscending

    private var visiblePlayers: [Player] { players.filter { !hideArchived || !$0.isArchived } }
    private var playersByID: [UUID: Player] { Dictionary(uniqueKeysWithValues: players.map { ($0.id, $0) }) }

    private var rows: [PlayerStatLine] {
        let visibleIDs = Set(visiblePlayers.map(\.id))
        let lines = StatsCalculator.lines(from: matches.map(\.record), playerIDs: visiblePlayers.map(\.id))
        let names = Dictionary(uniqueKeysWithValues: players.map { ($0.id, $0.name) })
        // Players deleted from the roster cannot appear (only never-played players can be deleted).
        let shown = lines.values.filter { visibleIDs.contains($0.playerID) }
        return StatsCalculator.sorted(Array(shown), by: sortKey, ascending: ascending, names: names)
    }

    var body: some View {
        NavigationStack {
            Group {
                if players.isEmpty {
                    ContentUnavailableView("Zatím žádné statistiky", systemImage: "chart.bar.xaxis",
                                           description: Text("Přidej hráče a ulož první zápas."))
                } else {
                    table
                }
            }
            .navigationTitle("Statistiky")
            .navigationDestination(for: UUID.self) { id in
                if let player = playersByID[id] {
                    PlayerProfileView(player: player)
                }
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu("Filtr", systemImage: hideArchived ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle") {
                        Toggle("Skrýt archivované", isOn: $hideArchived)
                    }
                }
            }
        }
    }

    private var table: some View {
        List {
            Section {
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, line in
                    NavigationLink(value: line.playerID) {
                        StatRow(rank: index + 1, line: line, player: playersByID[line.playerID], highlight: sortKey)
                    }
                }
            } header: {
                StatHeader(sortKey: sortKey, ascending: ascending) { key in
                    if key == sortKey {
                        ascending.toggle()
                    } else {
                        sortKey = key
                        ascending = key.defaultAscending
                    }
                }
            } footer: {
                Text(footerText)
            }
        }
        .listStyle(.plain)
    }

    private var footerText: String {
        "Počítá se \(matches.count) \(matches.count == 1 ? "uložený zápas" : (2...4).contains(matches.count) ? "uložené zápasy" : "uložených zápasů"). Klepnutím na sloupec změníš řazení."
    }
}

/// Fixed column widths shared by header and rows.
private enum StatColumns {
    static let rank: CGFloat = 22
    static let number: CGFloat = 28
    static let points: CGFloat = 30
    static let perGame: CGFloat = 40
    static func width(_ key: StatSortKey) -> CGFloat? {
        switch key {
        case .name: nil
        case .games, .goals, .assists: number
        case .points: points
        case .pointsPerGame: perGame
        }
    }
}

private struct StatHeader: View {
    let sortKey: StatSortKey
    let ascending: Bool
    var onTap: (StatSortKey) -> Void

    var body: some View {
        HStack(spacing: 4) {
            Text("#").frame(width: StatColumns.rank, alignment: .leading)
            ForEach(StatSortKey.allCases) { key in
                Button {
                    onTap(key)
                } label: {
                    HStack(spacing: 1) {
                        Text(key.shortTitle)
                        if key == sortKey {
                            Image(systemName: ascending ? "chevron.up" : "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                        }
                    }
                    .frame(maxWidth: key == .name ? .infinity : nil, alignment: key == .name ? .leading : .trailing)
                    .frame(width: StatColumns.width(key), alignment: .trailing)
                    .foregroundStyle(key == sortKey ? Color.accentColor : .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Řadit podle: \(key.accessibilityTitle)")
                .accessibilityAddTraits(key == sortKey ? .isSelected : [])
            }
        }
        .font(.caption.weight(.semibold))
        .textCase(nil)
        .padding(.trailing, 18) // room for the navigation chevron in rows
    }
}

private struct StatRow: View {
    let rank: Int
    let line: PlayerStatLine
    let player: Player?
    let highlight: StatSortKey

    var body: some View {
        HStack(spacing: 4) {
            Text("\(rank).")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: StatColumns.rank, alignment: .leading)
            HStack(spacing: 8) {
                if let player {
                    AvatarView(player: player, size: 28)
                }
                Text(player?.name ?? "Neznámý hráč")
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .foregroundStyle(player?.isArchived == true ? .secondary : .primary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            value("\(line.games)", .games)
            value("\(line.goals)", .goals)
            value("\(line.assists)", .assists)
            value("\(line.points)", .points).fontWeight(.bold)
            value(line.pointsPerGame.formatted(.number.precision(.fractionLength(2))), .pointsPerGame)
        }
        .font(.subheadline)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(rank). \(player?.name ?? ""), zápasy \(line.games), góly \(line.goals), asistence \(line.assists), body \(line.points)")
    }

    private func value(_ text: String, _ key: StatSortKey) -> some View {
        Text(text)
            .monospacedDigit()
            .foregroundStyle(key == highlight ? Color.primary : .secondary)
            .frame(width: StatColumns.width(key), alignment: .trailing)
    }
}
