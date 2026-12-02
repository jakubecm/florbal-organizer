import PhotosUI
import SwiftData
import SwiftUI

/// Create or edit a player. Changes are applied only on "Uložit".
struct PlayerEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    let player: Player?

    @State private var name = ""
    @State private var role: PlayerRole = .field
    @State private var skills = SkillRatings()
    @State private var photoData: Data?
    @State private var photoItem: PhotosPickerItem?
    @State private var draftID = UUID()
    @State private var avatarStyle: AvatarStyle = .defaultPlayer
    @State private var avatarSeed = ""
    @State private var avatarLook: AvatarLook = .random
    @State private var didLoad = false

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        VStack(spacing: 12) {
                            AvatarView(
                                name: trimmedName,
                                colorSeed: player?.id ?? draftID,
                                photoData: photoData,
                                style: avatarStyle,
                                seed: avatarSeed,
                                look: avatarLook,
                                size: 96
                            )
                            HStack(spacing: 16) {
                                // The label closure is @Sendable, so compute the title outside of it.
                                let pickerTitle = photoData == nil ? "Vybrat fotku" : "Změnit fotku"
                                PhotosPicker(selection: $photoItem, matching: .images) {
                                    Text(pickerTitle)
                                }
                                if photoData != nil {
                                    Button("Odebrat", role: .destructive) { photoData = nil }
                                }
                            }
                            .buttonStyle(.borderless)
                            .font(.subheadline)
                        }
                        Spacer()
                    }
                }
                .listRowBackground(Color.clear)

                if photoData == nil {
                    avatarSection
                }

                Section("Jméno") {
                    TextField("Jméno a příjmení", text: $name)
                        .textContentType(.name)
                        .submitLabel(.done)
                }

                Section("Role") {
                    Picker("Role", selection: $role) {
                        ForEach(PlayerRole.allCases) { role in
                            Text(role.shortName).tag(role)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                Section {
                    ForEach(Skill.allCases) { skill in
                        HStack {
                            Label(skill.displayName, systemImage: skill.systemImage)
                            Spacer()
                            SkillDotsView(value: binding(for: skill), isEditable: true, dotSize: 16)
                        }
                        .accessibilityElement(children: .combine)
                    }
                } header: {
                    Text("Schopnosti")
                } footer: {
                    Text("Celkem \(skills.total) z \(SkillRatings.maxTotal). Klepnutím na tečku nastavíš hodnotu 0–5.")
                }
            }
            .navigationTitle(player == nil ? "Nový hráč" : "Upravit hráče")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zrušit") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit") { save() }
                        .disabled(trimmedName.isEmpty)
                }
            }
            .onAppear(perform: loadIfNeeded)
            .onChange(of: photoItem) { _, item in
                Task { await loadPhoto(from: item) }
            }
        }
    }

    private var avatarSection: some View {
        Section {
            Picker("Vzhled", selection: $avatarLook) {
                ForEach([AvatarLook.masculine, .feminine, .random]) { look in
                    Text(look.displayName).tag(look)
                }
            }
            .pickerStyle(.segmented)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(AvatarStyle.playerStyles) { style in
                        Button {
                            avatarStyle = style
                        } label: {
                            VStack(spacing: 6) {
                                AvatarView(name: trimmedName, colorSeed: player?.id ?? draftID, style: style, seed: avatarSeed, look: avatarLook, size: 56)
                                    .overlay {
                                        Circle().strokeBorder(Color.accentColor, lineWidth: style == avatarStyle ? 3 : 0)
                                    }
                                Text(style.displayName)
                                    .font(.caption2)
                                    .foregroundStyle(style == avatarStyle ? Color.accentColor : .secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Styl \(style.displayName)")
                        .accessibilityAddTraits(style == avatarStyle ? .isSelected : [])
                    }
                }
                .padding(.vertical, 4)
            }
            Button("Přegenerovat avatar", systemImage: "arrow.triangle.2.circlepath") {
                avatarSeed = UUID().uuidString
            }
        } header: {
            Text("Avatar")
        } footer: {
            Text(avatarFooter)
        }
    }

    private var avatarFooter: String {
        var text = "Bez vlastní fotky se použije vygenerovaný avatar. Bez internetu se zobrazí iniciály."
        if avatarLook != .random, !avatarStyle.supportsLook {
            text += " Styl \(avatarStyle.displayName) vzhled podle pohlaví nerozlišuje."
        }
        return text
    }

    private func binding(for skill: Skill) -> Binding<Int> {
        Binding(get: { skills[skill] }, set: { skills[skill] = $0 })
    }

    private func loadIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        guard let player else {
            skills = .defaultForNewPlayer
            avatarSeed = draftID.uuidString
            return
        }
        name = player.name
        role = player.role
        skills = player.skills
        photoData = player.photoData
        avatarStyle = player.avatar
        avatarSeed = player.avatarSeed
        avatarLook = player.avatarLook
    }

    private func loadPhoto(from item: PhotosPickerItem?) async {
        guard let item, let data = try? await item.loadTransferable(type: Data.self) else { return }
        photoData = ImageDownscaler.downscaledJPEG(from: data)
    }

    private func save() {
        if let player {
            player.name = trimmedName
            player.role = role
            player.skills = skills
            player.photoData = photoData
            player.avatar = avatarStyle
            player.avatarSeed = avatarSeed
            player.avatarLook = avatarLook
        } else {
            let newPlayer = Player(
                id: draftID,
                name: trimmedName,
                role: role,
                skills: skills,
                photoData: photoData,
                avatarStyle: avatarStyle.rawValue,
                avatarSeed: avatarSeed,
                avatarLook: avatarLook
            )
            modelContext.insert(newPlayer)
        }
        dismiss()
    }
}

#Preview {
    PlayerEditView(player: nil)
        .modelContainer(PreviewData.container)
}
