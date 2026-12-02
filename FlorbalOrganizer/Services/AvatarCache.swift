import Foundation

/// Persistent avatar storage. Lives in Application Support (not Caches) so avatars work offline.
actor AvatarCache {
    private let directory: URL
    private var memory: [String: Data] = [:]

    init(directory: URL? = nil) {
        if let directory {
            self.directory = directory
        } else {
            let base = (try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true))
                ?? FileManager.default.temporaryDirectory
            self.directory = base.appending(path: "Avatars", directoryHint: .isDirectory)
        }
    }

    /// Files for `.random` keep their original name, so avatars cached before looks existed stay valid.
    static func key(style: AvatarStyle, seed: String, look: AvatarLook = .random) -> String {
        let safeSeed = seed.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) || $0 == "-" ? String($0) : "_" }.joined()
        let lookSuffix = DiceBearAPI.tags(for: look, style: style) == nil ? "" : "-\(look.rawValue)"
        return "\(style.rawValue)-\(safeSeed)\(lookSuffix)-\(DiceBearAPI.pngSize).png"
    }

    func data(for key: String) -> Data? {
        if let cached = memory[key] { return cached }
        guard let data = try? Data(contentsOf: fileURL(for: key)) else { return nil }
        memory[key] = data
        return data
    }

    func store(_ data: Data, for key: String) {
        memory[key] = data
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: fileURL(for: key), options: .atomic)
        } catch {
            // Disk write failure only costs a re-download later.
        }
    }

    /// Removes everything (used by "Smazat všechna data").
    func removeAll() {
        memory.removeAll()
        try? FileManager.default.removeItem(at: directory)
    }

    private func fileURL(for key: String) -> URL {
        directory.appending(path: key)
    }
}
