import SwiftUI

/// Side-by-side comparison of two teams: total and per-skill sums as opposing bars.
struct StrengthComparisonView: View {
    let left: TeamStrength
    let right: TeamStrength
    let leftColor: Color
    let rightColor: Color

    var body: some View {
        VStack(spacing: 10) {
            row(title: "Síla celkem", left: left.total, right: right.total, emphasized: true)
            Divider()
            ForEach(Skill.allCases) { skill in
                row(title: skill.displayName, left: left[skill], right: right[skill], emphasized: false)
            }
        }
    }

    private func row(title: String, left: Int, right: Int, emphasized: Bool) -> some View {
        let maxValue = max(left, right, 1)
        return VStack(spacing: 4) {
            HStack {
                Text("\(left)").monospacedDigit().fontWeight(left > right ? .bold : .regular)
                Spacer()
                Text(title).foregroundStyle(.secondary)
                Spacer()
                Text("\(right)").monospacedDigit().fontWeight(right > left ? .bold : .regular)
            }
            .font(emphasized ? .headline : .subheadline)
            GeometryReader { proxy in
                let half = proxy.size.width / 2 - 2
                HStack(spacing: 4) {
                    HStack {
                        Spacer(minLength: 0)
                        Capsule().fill(leftColor).frame(width: half * CGFloat(left) / CGFloat(maxValue))
                    }
                    HStack {
                        Capsule().fill(rightColor).frame(width: half * CGFloat(right) / CGFloat(maxValue))
                        Spacer(minLength: 0)
                    }
                }
            }
            .frame(height: emphasized ? 8 : 5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(title): \(left) proti \(right)")
    }
}
