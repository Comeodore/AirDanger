import SwiftUI
import WidgetKit

struct LockScreenActivityView: View {
    let state: ThreatActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        HStack(spacing: 11) {
            ThreatBadge(level: state.level, isStale: isStale)
            VStack(alignment: .leading, spacing: 3) {
                ThreatMessage(state: state)
                    .frame(maxWidth: .infinity, alignment: .leading)
                SummaryLine(state: state)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .accessibilityElement(children: .combine)
        .activityBackgroundTint(Color(red: 0.11, green: 0.11, blue: 0.12).opacity(0.93))
        .activitySystemActionForegroundColor(.white)
    }
}
