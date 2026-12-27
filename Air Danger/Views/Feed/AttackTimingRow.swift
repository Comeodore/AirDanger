import SwiftUI

struct AttackTimingRow: View {
    let timing: AttackTiming

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(timing.range)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
            if let duration = timing.duration {
                Text(duration)
                    .font(.caption)
                    .foregroundStyle(Color(.tertiaryLabel))
            }
        }
        .monospacedDigit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(timing.spokenText)
        .feedRowInsets()
    }
}
