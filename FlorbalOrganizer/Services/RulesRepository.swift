import Foundation

enum RulesRepository {
    enum LoadError: Error {
        case missingFile
    }

    /// Loads the bundled rules.json.
    static func load(from bundle: Bundle = .main) throws -> RulesBook {
        guard let url = bundle.url(forResource: "rules", withExtension: "json") else { throw LoadError.missingFile }
        return try JSONDecoder().decode(RulesBook.self, from: Data(contentsOf: url))
    }
}
