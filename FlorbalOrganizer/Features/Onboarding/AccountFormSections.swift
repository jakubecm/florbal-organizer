import PhotosUI
import SwiftData
import SwiftUI

/// Editable values of the local account, shared by onboarding and settings.
struct AccountDraft: Equatable {
    var name = ""
    var photoData: Data?
    var link: AccountPlayerLink = .none

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var isValid: Bool { !trimmedName.isEmpty }

    init() {}

    init(account: UserAccount) {
        name = account.name
        photoData = account.photoData
        link = account.linkedPlayerID.map(AccountPlayerLink.existing) ?? .none
    }
}

/// Form sections for name, optional photo and the optional "to jsem já" roster link.
struct AccountFormSections: View {
    @Binding var draft: AccountDraft
    @Query(filter: #Predicate<Player> { !$0.isArchived }, sort: \Player.name) private var players: [Player]
    @State private var photoItem: PhotosPickerItem?
    @State private var avatarSeed = UUID()

    var body: some View {
        Section {
            HStack {
                Spacer()
                VStack(spacing: 12) {
                    InitialsAvatar(name: draft.trimmedName, colorSeed: avatarSeed, photoData: draft.photoData, size: 96)
                    HStack(spacing: 16) {
                        // The label closure is @Sendable, so compute the title outside of it.
                        let pickerTitle = draft.photoData == nil ? "Přidat fotku" : "Změnit fotku"
                        PhotosPicker(selection: $photoItem, matching: .images) {
                            Text(pickerTitle)
                        }
                        if draft.photoData != nil {
                            Button("Odebrat", role: .destructive) { draft.photoData = nil }
                        }
                    }
                    .buttonStyle(.borderless)
                    .font(.subheadline)
                }
                Spacer()
            }
        } footer: {
            Text("Fotka je volitelná.")
                .frame(maxWidth: .infinity)
        }
        .listRowBackground(Color.clear)
        .onChange(of: photoItem) { _, item in
            Task {
                guard let item, let data = try? await item.loadTransferable(type: Data.self) else { return }
                draft.photoData = ImageDownscaler.downscaledJPEG(from: data)
            }
        }

        Section("Jméno") {
            TextField("Tvoje jméno", text: $draft.name)
                .textContentType(.name)
                .submitLabel(.done)
        }

        Section {
            Picker("Hráč", selection: $draft.link) {
                Text("Nepropojovat").tag(AccountPlayerLink.none)
                Text("Vytvořit nového").tag(AccountPlayerLink.createNew)
                if !players.isEmpty {
                    Divider()
                    ForEach(players) { player in
                        Text(player.name).tag(AccountPlayerLink.existing(player.id))
                    }
                }
            }
            .pickerStyle(.menu)
        } header: {
            Text("To jsem já")
        } footer: {
            Text("Hraješ taky? Vyber se ze soupisky, nebo vytvoř nového hráče se svým jménem. Propojení jde kdykoli změnit.")
        }
    }
}
