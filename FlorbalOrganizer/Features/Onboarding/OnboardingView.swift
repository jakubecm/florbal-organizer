import SwiftData
import SwiftUI

/// First-launch flow: a short welcome and creation of the local organizer account.
struct OnboardingView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var draft = AccountDraft()
    @State private var showsForm = false

    var body: some View {
        NavigationStack {
            if showsForm {
                Form {
                    AccountFormSections(draft: $draft)
                    Section {
                        Button {
                            AccountStore.save(name: draft.name, photoData: draft.photoData, link: draft.link, in: modelContext)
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
                .navigationTitle("Tvůj účet")
            } else {
                welcome
            }
        }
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
            }
            .padding(.top, 8)
            Spacer()
            Button {
                withAnimation { showsForm = true }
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
