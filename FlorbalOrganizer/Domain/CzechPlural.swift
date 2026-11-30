import Foundation

/// Czech plural forms for counts: 1 → one, 2–4 → few, 0 and 5+ → many.
enum CzechPlural {
    static func form(_ count: Int, one: String, few: String, many: String) -> String {
        switch abs(count) {
        case 1: one
        case 2...4: few
        default: many
        }
    }

    /// "3 hráči", "5 hráčů", "1 hráč".
    static func counted(_ count: Int, one: String, few: String, many: String) -> String {
        "\(count) \(form(count, one: one, few: few, many: many))"
    }

    static func players(_ count: Int) -> String { counted(count, one: "hráč", few: "hráči", many: "hráčů") }
    static func teams(_ count: Int) -> String { counted(count, one: "tým", few: "týmy", many: "týmů") }
    static func touches(_ count: Int) -> String { counted(count, one: "dotyk", few: "dotyky", many: "dotyků") }
}
