import SwiftUI

extension EnvironmentValues {
    /// Avatar source; previews and tests can inject a mock.
    @Entry var avatarProvider: any AvatarProviding = AvatarRepository.shared
}

/// Avatar with fallbacks: own photo → DiceBear PNG (cached, else downloaded) → initials.
struct AvatarView: View {
    let name: String
    let colorSeed: UUID
    var photoData: Data?
    let style: AvatarStyle
    let seed: String
    var size: CGFloat = 40

    @Environment(\.avatarProvider) private var provider
    @State private var generated: UIImage?

    var body: some View {
        Group {
            if photoData == nil, let generated {
                Image(uiImage: generated)
                    .resizable()
                    .scaledToFit()
                    .background(Color(.secondarySystemFill))
                    .frame(width: size, height: size)
                    .clipShape(Circle())
                    .accessibilityHidden(true)
            } else {
                InitialsAvatar(name: name, colorSeed: colorSeed, photoData: photoData, size: size)
            }
        }
        .task(id: "\(style.rawValue)|\(seed)|\(photoData == nil)") {
            await load()
        }
    }

    private func load() async {
        generated = nil
        guard photoData == nil else { return }
        if let cached = await provider.cachedAvatarPNG(style: style, seed: seed) {
            generated = UIImage(data: cached)
            return
        }
        // Offline or API failure: keep the initials fallback.
        guard let data = try? await provider.avatarPNG(style: style, seed: seed), !Task.isCancelled else { return }
        withAnimation(.easeIn(duration: 0.2)) {
            generated = UIImage(data: data)
        }
    }
}

extension AvatarView {
    init(player: Player, size: CGFloat = 40) {
        self.init(
            name: player.name,
            colorSeed: player.id,
            photoData: player.photoData,
            style: player.avatar,
            seed: player.avatarSeed,
            size: size
        )
    }
}
