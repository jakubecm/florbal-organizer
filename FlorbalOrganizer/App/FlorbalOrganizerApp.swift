import SwiftData
import SwiftUI

@main
struct FlorbalOrganizerApp: App {
    private let container: ModelContainer

    init() {
        container = AppSchema.makeContainer()
        #if DEBUG
        DebugSeeding.seedIfRequested(container.mainContext)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
