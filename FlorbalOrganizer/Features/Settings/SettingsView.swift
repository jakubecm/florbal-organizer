import SwiftData
import SwiftUI

/// App settings: account, default teams, data (sample data, reset) and about with attributions.
struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \UserAccount.createdAt) private var accounts: [UserAccount]
    @Query private var players: [Player]
    @State private var confirmSampleData = false
    @State private var loadedSample: SampleDataLoader.Result?
    @State private var confirmDeleteAll = false
    @State private var deleteFailed = false

    var body: some View {
        Form {
            if let account = accounts.first {
                Section("Účet") {
                    NavigationLink {
                        AccountEditView(account: account)
                    } label: {
                        HStack(spacing: 12) {
                            InitialsAvatar(name: account.name, colorSeed: account.linkedPlayerID ?? Self.accountColorSeed, photoData: account.photoData, size: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(account.name).font(.body.weight(.medium))
                                Text(linkedPlayerDescription(for: account))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            Section {
                TeamDefaultsRow(index: 0)
                TeamDefaultsRow(index: 1)
            } header: {
                Text("Týmy v zápase")
            } footer: {
                Text("Výchozí názvy a barvy dvou týmů při zakládání zápasu.")
            }

            Section {
                Button("Načíst ukázková data", systemImage: "tray.and.arrow.down") {
                    if SampleDataLoader.storeHasData(modelContext) {
                        confirmSampleData = true
                    } else {
                        loadSampleData()
                    }
                }
                Button("Smazat všechna data", systemImage: "trash", role: .destructive) {
                    confirmDeleteAll = true
                }
                .foregroundStyle(.red)
            } header: {
                Text("Data")
            } footer: {
                Text("Ukázková data přidají \(SampleDataFactory.roster.count) smyšlených hráčů a několik odehraných zápasů. Smazání odstraní hráče, zápasy, turnaje, statistiky, účet i stažené avatary.")
            }

            AboutSection()
        }
        .navigationTitle("Nastavení")
        .confirmationDialog("Přidat ukázková data?", isPresented: $confirmSampleData, titleVisibility: .visible) {
            Button("Přidat ukázková data") { loadSampleData() }
        } message: {
            Text("Ukázkoví hráči a zápasy se přidají ke stávajícím datům a započítají se do statistik.")
        }
        .alert("Smazat všechna data?", isPresented: $confirmDeleteAll) {
            Button("Smazat vše", role: .destructive) { deleteAll() }
            Button("Zrušit", role: .cancel) {}
        } message: {
            Text("Hráči, zápasy, turnaje, statistiky i tvůj účet se nevratně smažou a aplikace se vrátí na úvodní obrazovku.")
        }
        .alert("Data se nepodařilo smazat", isPresented: $deleteFailed) {
            Button("OK", role: .cancel) {}
        }
        .alert(
            "Ukázková data načtena",
            isPresented: Binding(get: { loadedSample != nil }, set: { if !$0 { loadedSample = nil } })
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            if let loadedSample {
                Text("Přidáno \(loadedSample.players) hráčů a \(loadedSample.matches) uložených zápasů.")
            }
        }
    }

    private func deleteAll() {
        Task {
            do {
                try await DataReset.deleteAll(in: modelContext)
            } catch {
                deleteFailed = true
            }
        }
    }

    private func loadSampleData() {
        var rng = SystemRandomNumberGenerator()
        loadedSample = SampleDataLoader.load(into: modelContext, using: &rng)
    }

    private func linkedPlayerDescription(for account: UserAccount) -> String {
        guard let id = account.linkedPlayerID, let player = players.first(where: { $0.id == id }) else {
            return "Organizátor, bez propojení se soupiskou"
        }
        return "Na soupisce jako \(player.name)"
    }

    private static let accountColorSeed = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
}

/// Name and color of one default match team.
private struct TeamDefaultsRow: View {
    let index: Int
    @AppStorage private var name: String
    @AppStorage private var colorHex: String

    init(index: Int) {
        self.index = index
        _name = AppStorage(wrappedValue: TeamSettings.defaultNames[index], TeamSettings.nameKeys[index])
        _colorHex = AppStorage(wrappedValue: TeamSettings.defaultColors[index], TeamSettings.colorKeys[index])
    }

    var body: some View {
        HStack {
            Circle()
                .fill(Color(hex: colorHex))
                .frame(width: 14, height: 14)
            TextField("Tým \(index + 1)", text: $name)
            ColorPicker(
                "Barva týmu \(name)",
                selection: Binding(get: { Color(hex: colorHex) }, set: { colorHex = $0.hexString }),
                supportsOpacity: false
            )
            .labelsHidden()
        }
    }
}
