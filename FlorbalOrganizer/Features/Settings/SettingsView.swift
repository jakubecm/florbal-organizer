import SwiftData
import SwiftUI

/// App settings. Sample data, data reset and about are added in later steps.
struct SettingsView: View {
    @Query(sort: \UserAccount.createdAt) private var accounts: [UserAccount]
    @Query private var players: [Player]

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
        }
        .navigationTitle("Nastavení")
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
