import SwiftData
import SwiftUI

/// First-launch flow: a short welcome and creation of the local organizer account.
struct OnboardingView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var draft = AccountDraft()

    var body: some View {
        NavigationStack {
            welcome
        }
    }

    private var accountForm: some View {
        Form {
            Section {
                VStack(spacing: 8) {
                    Text("Tvůj účet")
                        .font(.title.bold())
                    Text("Účet je jen v tomhle telefonu. Žádná registrace, e‑mail ani heslo – jméno a fotka se nikam neposílají. Smazat ho jde kdykoli v Nastavení.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8))

            AccountFormSections(draft: $draft)

            Section {
                Button {
                    AccountStore.save(
                        name: draft.name,
                        photoData: draft.photoData,
                        link: draft.link,
                        newPlayerID: draft.newPlayerID,
                        newPlayerLook: draft.newPlayerLook,
                        in: modelContext
                    )
                } label: {
                    Text("Začít")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(!draft.isValid)
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var welcome: some View {
        VStack(spacing: 24) {
            Spacer()
            Image(systemName: "figure.hockey")
                .font(.system(size: 88))
                .foregroundStyle(.tint)
            VStack(spacing: 8) {
                Text("Florbal Organizer")
                    .font(.largeTitle.bold())
                Text("Soupiska, vyrovnané týmy, zápis zápasů, statistiky a turnaje. Všechno zůstává jen v tomhle telefonu.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            VStack(alignment: .leading, spacing: 14) {
                feature("person.3", "Soupiska se schopnostmi hráčů")
                feature("scalemass", "Automaticky vyrovnané týmy")
                feature("sportscourt", "Živý zápis gólů a asistencí")
                feature("trophy", "Turnaje s pavoukem")
                feature("lock.shield", "Bez registrace, data jen v telefonu")
            }
            .padding(.top, 8)
            Spacer()
            NavigationLink {
                accountForm
            } label: {
                Text("Pokračovat")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(24)
    }

    private func feature(_ systemImage: String, _ text: String) -> some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(.tint)
                .frame(width: 28)
        }
    }
}

#Preview {
    OnboardingView()
        .modelContainer(PreviewData.container)
}
