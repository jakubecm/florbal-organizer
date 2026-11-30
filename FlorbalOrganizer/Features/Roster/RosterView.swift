import SwiftData
import SwiftUI

struct RosterView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Player.name, order: .forward) private var players: [Player]
    @Query private var accounts: [UserAccount]

    @State private var showArchived = false
    @State private var editorTarget: EditorTarget?
    @State private var playerToDelete: Player?

    private var activePlayers: [Player] { players.filter { !$0.isArchived } }
    private var archivedPlayers: [Player] { players.filter(\.isArchived) }

    var body: some View {
        NavigationStack {
            List {
                if activePlayers.isEmpty {
                    ContentUnavailableView {
                        Label("Žádní hráči", systemImage: "person.3")
                    } description: {
                        Text("Přidej hráče tlačítkem +.")
                    }
                    .listRowBackground(Color.clear)
                } else {
                    Section("Aktivní (\(activePlayers.count))") {
                        ForEach(activePlayers) { row(for: $0) }
                    }
                }

                if showArchived && !archivedPlayers.isEmpty {
                    Section("Archivovaní (\(archivedPlayers.count))") {
                        ForEach(archivedPlayers) { row(for: $0) }
                    }
                }
            }
            .navigationTitle("Soupiska")
            .navigationDestination(for: UUID.self) { id in
                if let player = players.first(where: { $0.id == id }) {
                    PlayerProfileView(player: player)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !archivedPlayers.isEmpty {
                        Toggle(isOn: $showArchived) {
                            Label("Archivovaní", systemImage: "archivebox")
                        }
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Přidat hráče", systemImage: "plus") {
                        editorTarget = .new
                    }
                }
            }
            .sheet(item: $editorTarget) { target in
                PlayerEditView(player: target.player)
            }
            .confirmationDialog(
                "Smazat hráče \(playerToDelete?.name ?? "")?",
                isPresented: Binding(get: { playerToDelete != nil }, set: { if !$0 { playerToDelete = nil } }),
                titleVisibility: .visible
            ) {
                Button("Smazat", role: .destructive) {
                    if let playerToDelete { modelContext.delete(playerToDelete) }
                    playerToDelete = nil
                }
            } message: {
                Text("Hráč zatím neodehrál žádný zápas, smaže se natrvalo.")
            }
        }
    }

    private func row(for player: Player) -> some View {
        NavigationLink(value: player.id) {
            PlayerRow(player: player, isMe: accounts.first?.linkedPlayerID == player.id)
        }
        .swipeActions(edge: .trailing) {
            if PlayerDeletionPolicy.canDelete(player, in: modelContext) {
                Button("Smazat", systemImage: "trash", role: .destructive) {
                    playerToDelete = player
                }
            }
            Button(
                player.isArchived ? "Obnovit" : "Archivovat",
                systemImage: player.isArchived ? "arrow.uturn.backward" : "archivebox"
            ) {
                withAnimation { player.isArchived.toggle() }
            }
            .tint(.orange)
        }
    }

    enum EditorTarget: Identifiable {
        case new
        case edit(Player)

        var id: String {
            switch self {
            case .new: "new"
            case .edit(let player): player.id.uuidString
            }
        }

        var player: Player? {
            if case .edit(let player) = self { player } else { nil }
        }
    }
}

struct PlayerRow: View {
    let player: Player
    var isMe = false

    var body: some View {
        HStack(spacing: 12) {
            AvatarView(player: player, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(player.name)
                        .font(.body.weight(.medium))
                        .foregroundStyle(player.isArchived ? .secondary : .primary)
                    if isMe {
                        Text("Já")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.15), in: Capsule())
                            .foregroundStyle(Color.accentColor)
                    }
                }
                HStack(spacing: 4) {
                    Image(systemName: player.role.systemImage)
                    Text(player.role.shortName)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(player.skills.total)")
                    .font(.title3.monospacedDigit().weight(.semibold))
                Text("síla")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
        }
        .padding(.vertical, 2)
    }
}

#Preview {
    RosterView()
        .modelContainer(PreviewData.container)
}
