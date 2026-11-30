import SwiftData
import SwiftUI

/// App settings. Team defaults, sample data, data reset and about are added in later steps.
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
