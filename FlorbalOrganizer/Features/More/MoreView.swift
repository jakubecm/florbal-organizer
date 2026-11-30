import SwiftUI

/// Secondary sections that do not fit into the five-tab bar.
struct MoreView: View {
    var body: some View {
        NavigationStack {
            List {
                NavigationLink {
                    ContentUnavailableView("Pravidla a tipy", systemImage: "book", description: Text("Připravujeme."))
                } label: {
                    Label("Pravidla a tipy", systemImage: "book")
                }
                NavigationLink {
                    ContentUnavailableView("Minihra", systemImage: "gamecontroller", description: Text("Připravujeme."))
                } label: {
                    Label("Minihra", systemImage: "gamecontroller")
                }
                NavigationLink {
                    ContentUnavailableView("Nastavení", systemImage: "gearshape", description: Text("Připravujeme."))
                } label: {
                    Label("Nastavení", systemImage: "gearshape")
                }
            }
            .navigationTitle("Více")
        }
    }
}
