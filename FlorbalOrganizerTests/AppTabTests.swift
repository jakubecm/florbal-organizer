import Testing
@testable import FlorbalOrganizer

struct AppTabTests {
    @Test func tabBarHasAtMostFiveTabs() {
        #expect(AppTab.allCases.count <= 5)
    }

    @Test func tabTitlesAreCzech() {
        #expect(AppTab.allCases.map(\.title) == ["Zápasy", "Turnaj", "Statistiky", "Soupiska", "Více"])
    }
}
