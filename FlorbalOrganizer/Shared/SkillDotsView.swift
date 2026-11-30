import SwiftUI

/// Row of dots representing a 0–5 rating. Tappable when `value` is a writable binding.
struct SkillDotsView: View {
    @Binding var value: Int
    var isEditable = false
    var dotSize: CGFloat = 12

    var body: some View {
        HStack(spacing: dotSize * 0.5) {
            ForEach(1...Skill.range.upperBound, id: \.self) { index in
                Circle()
                    .fill(index <= value ? Color.accentColor : Color.secondary.opacity(0.25))
                    .frame(width: dotSize, height: dotSize)
                    .contentShape(Rectangle().inset(by: -6))
                    .onTapGesture {
                        guard isEditable else { return }
                        // Tapping the current top dot clears it, so 0 is reachable.
                        value = (value == index) ? index - 1 : index
                    }
            }
        }
        .accessibilityElement()
        .accessibilityValue("\(value) z \(Skill.range.upperBound)")
        .accessibilityAdjustableAction { direction in
            guard isEditable else { return }
            switch direction {
            case .increment: value = min(value + 1, Skill.range.upperBound)
            case .decrement: value = max(value - 1, Skill.range.lowerBound)
            @unknown default: break
            }
        }
    }
}
