import SwiftUI

/// Horizontal knockout bracket: one column per round, matches vertically centred between their feeders.
struct BracketView: View {
    let bracket: BracketState
    let tournament: Tournament
    /// Played matches by ID, for scores.
    let matchesByID: [UUID: Match]
    var onSelect: (BracketMatch) -> Void

    private let cardHeight: CGFloat = 84
    private let spacing: CGFloat = 14
    private let columnWidth: CGFloat = 200

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 16) {
                ForEach(bracket.rounds.indices, id: \.self) { round in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(bracket.roundName(round))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        VStack(spacing: gap(for: round)) {
                            ForEach(bracket.rounds[round]) { match in
                                card(match)
                            }
                        }
                        .padding(.top, topInset(for: round))

                        if round == bracket.rounds.count - 1, let third = bracket.thirdPlace {
                            Text("O 3. místo")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .padding(.top, 24)
                            card(third)
                        }
                    }
                    .frame(width: columnWidth)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    /// Classic bracket geometry: each round doubles the slot height.
    private func gap(for round: Int) -> CGFloat {
        (cardHeight + spacing) * CGFloat(1 << round) - cardHeight
    }

    private func topInset(for round: Int) -> CGFloat {
        (cardHeight + spacing) * CGFloat((1 << round) - 1) / 2
    }

    private func card(_ match: BracketMatch) -> some View {
        Button {
            onSelect(match)
        } label: {
            BracketMatchCard(match: match, tournament: tournament, played: match.matchID.flatMap { matchesByID[$0] })
                .frame(height: cardHeight)
        }
        .buttonStyle(.plain)
        .disabled(match.isBye || (match.matchID == nil && !match.isReady))
    }
}

struct BracketMatchCard: View {
    let match: BracketMatch
    let tournament: Tournament
    let played: Match?

    var body: some View {
        VStack(spacing: 0) {
            row(teamID: match.homeTeamID, index: 0)
            Divider()
            row(teamID: match.awayTeamID, index: 1)
        }
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(borderColor, lineWidth: isHighlighted ? 2 : 0.5)
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(match.isReady ? "Klepnutím zápas spustíš" : "")
    }

    private var isHighlighted: Bool {
        (match.isReady && tournament.status == .active) || played?.status == .live
    }

    private var borderColor: Color {
        if played?.status == .live { return .green }
        return isHighlighted ? Color.accentColor : Color(.separator)
    }

    private func row(teamID: UUID?, index: Int) -> some View {
        let team = tournament.team(id: teamID)
        let isWinner = teamID != nil && teamID == match.winnerTeamID
        let isLoser = match.winnerTeamID != nil && teamID != nil && !isWinner
        return HStack(spacing: 8) {
            if let team {
                TeamLogoView(team: team, size: 24)
                Text(team.name)
                    .lineLimit(1)
                    .fontWeight(isWinner ? .bold : .regular)
                    .foregroundStyle(isLoser ? .secondary : .primary)
            } else {
                Image(systemName: match.isBye ? "arrow.right.circle" : "questionmark.circle")
                    .foregroundStyle(.tertiary)
                    .frame(width: 24)
                Text(match.isBye ? "volný los" : "čeká se")
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 4)
            if let played, !match.isBye {
                Text("\(played.score(ofTeam: index))")
                    .monospacedDigit()
                    .fontWeight(isWinner ? .bold : .regular)
                    .foregroundStyle(isLoser ? .secondary : .primary)
            }
            if isWinner, !match.isBye {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.green)
            }
        }
        .font(.subheadline)
        .padding(.horizontal, 10)
        .frame(maxHeight: .infinity)
    }
}
