import SwiftData
import SwiftUI

/// Opens a match by ID: live screen while it is being played, summary otherwise.
struct MatchDestinationView: View {
    @Environment(\.modelContext) private var modelContext
    @Query private var matches: [Match]

    init(matchID: UUID) {
        _matches = Query(filter: #Predicate<Match> { $0.id == matchID })
    }

    var body: some View {
        if let match = matches.first {
            if match.status == .live {
                LiveMatchView(match: match, context: modelContext)
            } else {
                MatchSummaryView(match: match)
            }
        } else {
            ContentUnavailableView("Zápas neexistuje", systemImage: "questionmark.circle")
        }
    }
}
