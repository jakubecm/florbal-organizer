import SwiftUI

/// Root of the app. Later decides between onboarding and the main tab bar.
struct RootView: View {
    @State private var selectedTab: AppTab = .matches

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab(AppTab.matches.title, systemImage: AppTab.matches.systemImage, value: .matches) {
                MatchesView()
            }
            Tab(AppTab.tournament.title, systemImage: AppTab.tournament.systemImage, value: .tournament) {
                TournamentView()
            }
            Tab(AppTab.stats.title, systemImage: AppTab.stats.systemImage, value: .stats) {
                StatsView()
            }
            Tab(AppTab.roster.title, systemImage: AppTab.roster.systemImage, value: .roster) {
                RosterView()
            }
            Tab(AppTab.more.title, systemImage: AppTab.more.systemImage, value: .more) {
                MoreView()
            }
        }
    }
}

#Preview {
    RootView()
}
