import SwiftData
import SwiftUI

/// Multi-select of active roster players; hands the selection to `destination`.
struct ParticipantPickerView<Destination: View>: View {
    var minimum = 2
    var continueTitle = "Rozdělit do týmů"
    @ViewBuilder var destination: ([Player]) -> Destination

    @Query(filter: #Predicate<Player> { !$0.isArchived }, sort: \Player.name) private var players: [Player]
    @State private var selection: Set<UUID> = []

    private var selectedPlayers: [Player] { players.filter { selection.contains($0.id) } }
    private var allSelected: Bool { !players.isEmpty && selection.count == players.count }

    var body: some View {
        List {
            if players.isEmpty {
                ContentUnavailableView("Soupiska je prázdná", systemImage: "person.3", description: Text("Nejdřív přidej hráče na kartě Soupiska."))
            } else {
                Section {
                    ForEach(players) { player in
                        Button {
                            toggle(player.id)
                        } label: {
                            HStack(spacing: 12) {
                                AvatarView(player: player, size: 36)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(player.name)
                                    HStack(spacing: 4) {
                                        Image(systemName: player.role.systemImage)
                                        Text(player.role.shortName)
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: selection.contains(player.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(selection.contains(player.id) ? Color.accentColor : Color.secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selection.contains(player.id) ? .isSelected : [])
                    }
                } header: {
                    HStack {
                        Text("Vybráno \(selection.count) z \(players.count)")
                        Spacer()
                        Button(allSelected ? "Zrušit výběr" : "Vybrat vše") {
                            selection = allSelected ? [] : Set(players.map(\.id))
                        }
                        .font(.footnote)
                        .textCase(nil)
                    }
                }
            }
        }
        .navigationTitle("Kdo hraje?")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            NavigationLink {
                destination(selectedPlayers)
            } label: {
                Text(selection.count < minimum ? "Vyber aspoň \(minimum) hráče" : "\(continueTitle) (\(selection.count))")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(selection.count < minimum)
            .padding()
            .background(.bar)
        }
    }

    private func toggle(_ id: UUID) {
        if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
    }
}
