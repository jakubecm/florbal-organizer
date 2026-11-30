import SwiftUI

/// Circular avatar showing a photo if available, otherwise initials on a stable color.
/// DiceBear avatars are layered on top of this in the avatar step.
struct InitialsAvatar: View {
    let name: String
    let colorSeed: UUID
    var photoData: Data?
    var size: CGFloat = 40

    var body: some View {
        Group {
            if let photoData, let image = UIImage(data: photoData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Rectangle().fill(Self.color(for: colorSeed).gradient)
                    Text(NameFormatting.initials(of: name))
                        .font(.system(size: size * 0.4, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    private static let palette: [Color] = [.blue, .green, .orange, .pink, .purple, .teal, .indigo, .red, .mint, .brown]

    /// Deterministic across launches (unlike `hashValue`).
    static func color(for id: UUID) -> Color {
        let bytes = withUnsafeBytes(of: id.uuid) { Array($0) }
        let sum = bytes.reduce(0) { $0 &+ Int($1) }
        return palette[sum % palette.count]
    }
}
