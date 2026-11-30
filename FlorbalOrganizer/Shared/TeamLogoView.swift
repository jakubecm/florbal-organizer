import SwiftUI

/// Generated team logo (DiceBear "shapes", seed = team ID) with a ring in the team color.
struct TeamLogoView: View {
    let team: TournamentTeam
    var size: CGFloat = 32

    var body: some View {
        AvatarView(name: team.name, colorSeed: team.id, style: .teamLogo, seed: team.id.uuidString, size: size)
            .overlay {
                Circle().strokeBorder(Color(hex: team.colorHex), lineWidth: max(2, size / 14))
            }
    }
}
