import Foundation

/// Default names and colors of the two match teams, stored in UserDefaults (@AppStorage keys).
enum TeamSettings {
    static let nameKeys = ["team0Name", "team1Name"]
    static let colorKeys = ["team0Color", "team1Color"]
    static let defaultNames = ["Žlutí", "Barevní"]
    static let defaultColors = ["#F5C518", "#7B3FE4"]

    static func names(from defaults: UserDefaults = .standard) -> [String] {
        nameKeys.indices.map { index in
            let stored = defaults.string(forKey: nameKeys[index])?.trimmingCharacters(in: .whitespaces) ?? ""
            return stored.isEmpty ? defaultNames[index] : stored
        }
    }

    static func colors(from defaults: UserDefaults = .standard) -> [String] {
        colorKeys.indices.map { defaults.string(forKey: colorKeys[$0]) ?? defaultColors[$0] }
    }
}
