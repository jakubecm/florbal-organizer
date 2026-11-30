import Foundation

enum NameFormatting {
    /// Up to two uppercase initials, e.g. "Jan Novák" → "JN", "Petr" → "P", "" → "?".
    static func initials(of name: String) -> String {
        let parts = name.split(whereSeparator: \.isWhitespace).prefix(2)
        let letters = parts.compactMap(\.first).map { String($0).uppercased() }
        return letters.isEmpty ? "?" : letters.joined()
    }
}
