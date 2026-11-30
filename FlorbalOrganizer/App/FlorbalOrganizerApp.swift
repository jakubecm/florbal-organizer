import SwiftData
import SwiftUI

@main
struct FlorbalOrganizerApp: App {
    private let container = AppSchema.makeContainer()

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
