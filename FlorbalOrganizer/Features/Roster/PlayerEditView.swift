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
    @State private var didLoad = false

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        VStack(spacing: 12) {
                            InitialsAvatar(name: trimmedName, colorSeed: player?.id ?? draftID, photoData: photoData, size: 96)
                            HStack(spacing: 16) {
                                PhotosPicker(selection: $photoItem, matching: .images) {
                                    Text(photoData == nil ? "Vybrat fotku" : "Změnit fotku")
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

    private func binding(for skill: Skill) -> Binding<Int> {
        Binding(get: { skills[skill] }, set: { skills[skill] = $0 })
    }

    private func loadIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        guard let player else {
            skills = SkillRatings(Dictionary(uniqueKeysWithValues: Skill.allCases.map { ($0, 3) }))
            return
        }
        name = player.name
        role = player.role
        skills = player.skills
        photoData = player.photoData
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
        } else {
            let newPlayer = Player(id: draftID, name: trimmedName, role: role, skills: skills, photoData: photoData)
            modelContext.insert(newPlayer)
        }
        dismiss()
    }
}

#Preview {
    PlayerEditView(player: nil)
        .modelContainer(PreviewData.container)
}
