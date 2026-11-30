#if DEBUG
import Foundation
import SwiftData

/// DEBUG-only helper: launching with `-seedDebugRoster` fills an empty store with an account
/// and the sample data (14 players, 6 confirmed matches), deterministic via a fixed seed.
/// (`xcrun simctl launch <device> cz.florbalorganizer.FlorbalOrganizer -seedDebugRoster`)
@MainActor
enum DebugSeeding {
    static func seedIfRequested(_ context: ModelContext) {
        guard ProcessInfo.processInfo.arguments.contains("-seedDebugRoster") else { return }
        guard !SampleDataLoader.storeHasData(context) else { return }

        var rng = SplitMix64(seed: 2026)
        SampleDataLoader.load(into: context, using: &rng)
        if AccountStore.current(in: context) == nil {
            context.insert(UserAccount(name: "Organizátor"))
        }
        try? context.save()
    }
}
#endif
