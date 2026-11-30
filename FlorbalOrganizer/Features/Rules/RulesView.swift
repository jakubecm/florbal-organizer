import SwiftUI

/// "Pravidla a tipy": categories from the bundled JSON and links to the official rules.
struct RulesView: View {
    @State private var book: RulesBook?
    @State private var loadFailed = false

    var body: some View {
        List {
            if let book {
                Section {
                    ForEach(book.categories) { category in
                        NavigationLink {
                            RulesCategoryView(category: category)
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: category.systemImage)
                                    .font(.title3)
                                    .foregroundStyle(.tint)
                                    .frame(width: 32)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(category.title).font(.body.weight(.medium))
                                    Text(category.summary)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                } footer: {
                    Text("Texty jsou zjednodušené shrnutí vlastními slovy. Při sporu platí oficiální pravidla.")
                }

                Section("Oficiální pravidla") {
                    ForEach(book.officialLinks) { link in
                        Link(destination: link.url) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(link.title)
                                    Text(link.note).font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "arrow.up.right.square")
                            }
                        }
                    }
                }
            } else if loadFailed {
                ContentUnavailableView("Pravidla se nepodařilo načíst", systemImage: "exclamationmark.triangle")
            }
        }
        .navigationTitle("Pravidla a tipy")
        .task {
            guard book == nil else { return }
            do {
                book = try RulesRepository.load()
            } catch {
                loadFailed = true
            }
        }
    }
}

struct RulesCategoryView: View {
    let category: RulesBook.Category

    var body: some View {
        List {
            ForEach(category.items) { item in
                Section {
                    Text(item.text)
                        .font(.body)
                        .fixedSize(horizontal: false, vertical: true)
                } header: {
                    Text(item.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .textCase(nil)
                }
            }
        }
        .navigationTitle(category.title)
    }
}
