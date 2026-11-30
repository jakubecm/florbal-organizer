import SwiftUI

/// Sheet for entering or editing a goal: optional scorer, optional assist (team players only), minute.
/// Players are shown as a compact grid so a whole team fits on one screen.
struct GoalEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let teamName: String
    let teamColor: Color
    let players: [Player]
    let isNew: Bool
    var onSave: (GoalDraft, Int) -> Void
    var onDelete: (() -> Void)?

    @State private var draft: GoalDraft
    @State private var minute: Int

    init(
        teamName: String,
        teamColor: Color,
        players: [Player],
        draft: GoalDraft = GoalDraft(),
        minute: Int,
        isNew: Bool,
        onSave: @escaping (GoalDraft, Int) -> Void,
        onDelete: (() -> Void)? = nil
    ) {
        self.teamName = teamName
        self.teamColor = teamColor
        self.players = players
        self.isNew = isNew
        self.onSave = onSave
        self.onDelete = onDelete
        _draft = State(initialValue: draft)
        _minute = State(initialValue: minute)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    section("Střelec") {
                        PlayerChipGrid(
                            players: players,
                            selection: draft.scorerID,
                            noneTitle: "Bez střelce",
                            noneImage: "questionmark",
                            accent: teamColor
                        ) { id in
                            draft.scorerID = id
                            if id == nil || draft.assistID == id { draft.assistID = nil }
                        }
                    }

                    section("Asistence", footer: draft.scorerID == nil ? "Asistenci jde zadat až po výběru střelce." : nil) {
                        // The scorer stays in the grid (disabled) so chips do not shift under the finger.
                        PlayerChipGrid(
                            players: players,
                            selection: draft.assistID,
                            disabledID: draft.scorerID,
                            noneTitle: "Bez asistence",
                            noneImage: "minus",
                            accent: teamColor
                        ) { id in
                            draft.assistID = id
                        }
                        .disabled(draft.scorerID == nil)
                        .opacity(draft.scorerID == nil ? 0.4 : 1)
                    }

                    section("Minuta") {
                        Stepper(value: $minute, in: 1...999) {
                            Text("\(minute). minuta").monospacedDigit()
                        }
                        .padding(12)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
                    }

                    if let onDelete, !isNew {
                        Button("Smazat gól", systemImage: "trash", role: .destructive) {
                            onDelete()
                            dismiss()
                        }
                        .frame(maxWidth: .infinity)
                        .buttonStyle(.bordered)
                    }
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(isNew ? "Gól – \(teamName)" : "Upravit gól")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zrušit") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Uložit") {
                        onSave(draft, minute)
                        dismiss()
                    }
                }
            }
        }
    }

    private func section<Content: View>(_ title: String, footer: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            content()
            if let footer {
                Text(footer).font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}

/// Grid of selectable player chips with a leading "none" chip.
struct PlayerChipGrid: View {
    let players: [Player]
    let selection: UUID?
    var disabledID: UUID?
    let noneTitle: String
    let noneImage: String
    let accent: Color
    var onSelect: (UUID?) -> Void

    private let columns = [GridItem(.adaptive(minimum: 84), spacing: 10)]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            chip(isSelected: selection == nil, title: noneTitle, accessibility: noneTitle) {
                Image(systemName: noneImage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .background(Color(.tertiarySystemFill), in: Circle())
            } action: {
                onSelect(nil)
            }
            ForEach(players) { player in
                chip(isSelected: selection == player.id, title: firstName(player.name), accessibility: player.name) {
                    AvatarView(player: player, size: 44)
                } action: {
                    onSelect(player.id)
                }
                .disabled(player.id == disabledID)
                .opacity(player.id == disabledID ? 0.3 : 1)
            }
        }
    }

    private func chip<Icon: View>(
        isSelected: Bool,
        title: String,
        accessibility: String,
        @ViewBuilder icon: () -> Icon,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                icon()
                Text(title)
                    .font(.caption)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 3)
            }
            .overlay(alignment: .topTrailing) {
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.white, Color.accentColor)
                        .padding(4)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibility)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func firstName(_ name: String) -> String {
        String(name.split(separator: " ").first ?? Substring(name))
    }
}
