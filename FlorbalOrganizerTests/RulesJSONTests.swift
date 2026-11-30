import Foundation
import Testing
@testable import FlorbalOrganizer

struct RulesJSONTests {
    @Test func bundledRulesDecodeWithAllCategories() throws {
        let book = try RulesRepository.load()
        #expect(book.categories.map(\.id) == ["rules", "technique", "shooting", "passing", "tactics", "goalie"])
        #expect(book.categories.map(\.title) == ["Pravidla", "Technika", "Střelba", "Přihrávky", "Taktika", "Brankář"])
    }

    @Test func everyCategoryHasNonEmptyItems() throws {
        let book = try RulesRepository.load()
        for category in book.categories {
            #expect(category.items.count >= 3, "\(category.id)")
            #expect(category.items.allSatisfy { !$0.title.isEmpty && $0.text.count > 40 })
            #expect(Set(category.items.map(\.title)).count == category.items.count, "duplicate titles in \(category.id)")
        }
    }

    @Test func officialLinksAreHTTPS() throws {
        let book = try RulesRepository.load()
        #expect(!book.officialLinks.isEmpty)
        #expect(book.officialLinks.allSatisfy { $0.url.scheme == "https" })
    }

    @Test func missingFileThrows() {
        #expect(throws: RulesRepository.LoadError.self) {
            try RulesRepository.load(from: Bundle(for: BundleToken.self))
        }
    }
}

/// Class used only to get the test bundle (which does not contain rules.json).
private final class BundleToken {}
