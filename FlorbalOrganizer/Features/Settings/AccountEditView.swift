import SwiftData
import SwiftUI

struct AccountEditView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let account: UserAccount
    @State private var draft = AccountDraft()
    @State private var didLoad = false

    var body: some View {
        Form {
            AccountFormSections(draft: $draft)
        }
        .navigationTitle("Můj účet")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Uložit") {
                    AccountStore.save(
                        name: draft.name,
                        photoData: draft.photoData,
                        link: draft.link,
                        newPlayerID: draft.newPlayerID,
                        newPlayerLook: draft.newPlayerLook,
                        in: modelContext
                    )
                    dismiss()
                }
                .disabled(!draft.isValid)
            }
        }
        .onAppear {
            guard !didLoad else { return }
            didLoad = true
            draft = AccountDraft(account: account)
        }
    }
}
