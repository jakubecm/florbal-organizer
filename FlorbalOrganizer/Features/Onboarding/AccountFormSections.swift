import PhotosUI
import SwiftData
import SwiftUI

/// Editable values of the local account, shared by onboarding and settings.
struct AccountDraft: Equatable {
    var name = ""
    var photoData: Data?
    var link: AccountPlayerLink = .none
    /// Used only when a new roster player is created (`link == .createNew`); the ID doubles as the avatar seed.
    var newPlayerID = UUID()
    var newPlayerLook: AvatarLook = .random

    var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var isValid: Bool { !trimmedName.isEmpty }

    init() {}

    init(account: UserAccount) {
        name = account.name
        photoData = account.photoData
        link = account.linkedPlayerID.map(AccountPlayerLink.existing) ?? .none
    }
}

/// Form sections for name, optional photo and whether the organizer also plays (roster link).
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
                    if draft.link == .createNew, draft.photoData == nil {
                        // Preview of the avatar the new roster player will get.
                        AvatarView(
                            name: draft.trimmedName,
                            colorSeed: draft.newPlayerID,
                            style: .defaultPlayer,
                            seed: draft.newPlayerID.uuidString,
                            look: draft.newPlayerLook,
                            size: 96
                        )
                    } else {
                        InitialsAvatar(name: draft.trimmedName, colorSeed: avatarSeed, photoData: draft.photoData, size: 96)
                    }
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
            choiceRow(
                "Přidat se na soupisku",
                detail: "Budeš v týmech i ve statistikách.",
                systemImage: "figure.hockey",
                isSelected: draft.link != .none
            ) {
                if draft.link == .none { draft.link = .createNew }
            }
            choiceRow(
                "Nehraju",
                detail: "Zápasy jen organizuješ.",
                systemImage: "list.clipboard",
                isSelected: draft.link == .none
            ) {
                draft.link = .none
            }
            if draft.link == .createNew {
                HStack(spacing: 12) {
                    Text("Avatar")
                    Picker("Avatar", selection: $draft.newPlayerLook) {
                        ForEach([AvatarLook.masculine, .feminine, .random]) { look in
                            Text(look.displayName).tag(look)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
            }
            if draft.link != .none, !players.isEmpty {
                Picker("Na soupisce jako", selection: $draft.link) {
                    Text("Nový hráč").tag(AccountPlayerLink.createNew)
                    Divider()
                    ForEach(players) { player in
                        Text(player.name).tag(AccountPlayerLink.existing(player.id))
                    }
                }
                .pickerStyle(.menu)
            }
        } header: {
            Text("Hraješ, nebo jen plánuješ?")
        } footer: {
            Text(linkFooter)
        }
    }

    private var linkFooter: String {
        switch draft.link {
        case .none:
            "Na soupisce nebudeš. Změnit to jde kdykoli v Nastavení."
        case .createNew:
            "Přidáme tě na soupisku jako nového hráče se tvým jménem. Jak bude avatar vypadat, vidíš nahoře. Schopnosti si doplníš na kartě Soupiska."
        case .existing:
            "Účet se propojí s vybraným hráčem ze soupisky."
        }
    }

    private func choiceRow(
        _ title: String,
        detail: String,
        systemImage: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            withAnimation { action() }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.title3)
                    .foregroundStyle(.tint)
                    .frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).foregroundStyle(.primary)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
