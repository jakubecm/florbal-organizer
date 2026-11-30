import Foundation
import SwiftData

/// Single place listing all persisted model types.
enum AppSchema {
    static let models: [any PersistentModel.Type] = [
        Player.self,
        UserAccount.self,
        Match.self,
        Goal.self,
        Tournament.self,
    ]

    @MainActor
    static func makeContainer(inMemory: Bool = false) -> ModelContainer {
        let schema = Schema(models)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Nelze vytvořit úložiště dat: \(error)")
        }
    }
}
