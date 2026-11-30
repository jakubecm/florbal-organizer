import Foundation

/// Content of the bundled rules.json: floorball rules summary and tips by category.
struct RulesBook: Codable, Sendable, Equatable {
    struct Link: Codable, Sendable, Equatable, Identifiable {
        let title: String
        let note: String
        let url: URL
        var id: URL { url }
    }

    struct Item: Codable, Sendable, Equatable, Identifiable {
        let title: String
        let text: String
        var id: String { title }
    }

    struct Category: Codable, Sendable, Equatable, Identifiable {
        let id: String
        let title: String
        let systemImage: String
        let summary: String
        let items: [Item]
    }

    let officialLinks: [Link]
    let categories: [Category]
}
