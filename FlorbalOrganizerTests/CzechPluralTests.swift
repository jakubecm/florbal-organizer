import Testing
@testable import FlorbalOrganizer

struct CzechPluralTests {
    @Test(arguments: [(0, "0 hráčů"), (1, "1 hráč"), (2, "2 hráči"), (4, "4 hráči"), (5, "5 hráčů"), (12, "12 hráčů")])
    func players(count: Int, expected: String) {
        #expect(CzechPlural.players(count) == expected)
    }

    @Test func teamsAndTouches() {
        #expect(CzechPlural.teams(3) == "3 týmy")
        #expect(CzechPlural.teams(5) == "5 týmů")
        #expect(CzechPlural.touches(1) == "1 dotyk")
        #expect(CzechPlural.touches(9) == "9 dotyků")
    }
}
