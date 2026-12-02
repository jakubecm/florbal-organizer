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
    var look: AvatarLook = .random
    var size: CGFloat = 40

    @Environment(\.avatarProvider) private var provider
    @State private var generated: UIImage?

    private var memoKey: String { AvatarCache.key(style: style, seed: seed, look: look) }

    /// Freshly loaded image, else one decoded earlier anywhere in the app (renders without waiting).
    private var image: UIImage? {
        guard photoData == nil else { return nil }
        return generated ?? AvatarImageMemo.image(for: memoKey)
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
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
        .task(id: "\(memoKey)|\(photoData == nil)") {
            await load()
        }
    }

    private func load() async {
        let key = memoKey
        generated = AvatarImageMemo.image(for: key)
        guard photoData == nil, generated == nil else { return }
        if let cached = await provider.cachedAvatarPNG(style: style, seed: seed, look: look) {
            show(UIImage(data: cached), for: key, animated: false)
            return
        }
        // Offline or API failure: keep the initials fallback.
        guard let data = try? await provider.avatarPNG(style: style, seed: seed, look: look) else { return }
        show(UIImage(data: data), for: key, animated: true)
    }

    private func show(_ image: UIImage?, for key: String, animated: Bool) {
        guard let image else { return }
        // Remember the image even if this task was cancelled, so the next render has it.
        AvatarImageMemo.store(image, for: key)
        guard !Task.isCancelled, key == memoKey else { return }
        withAnimation(animated ? .easeIn(duration: 0.2) : nil) {
            generated = image
        }
    }
}

/// Decoded avatars shared by all `AvatarView`s, so list rows render a known avatar
/// synchronously instead of flashing initials (or getting stuck on them when a load task is cancelled).
@MainActor
enum AvatarImageMemo {
    private static var images: [String: UIImage] = [:]

    static func image(for key: String) -> UIImage? { images[key] }

    static func store(_ image: UIImage, for key: String) {
        if images.count > 300 { images.removeAll() }
        images[key] = image
    }

    static func removeAll() { images.removeAll() }
}

extension AvatarView {
    init(player: Player, size: CGFloat = 40) {
        self.init(
            name: player.name,
            colorSeed: player.id,
            photoData: player.photoData,
            style: player.avatar,
            seed: player.avatarSeed,
            look: player.avatarLook,
            size: size
        )
    }
}
