import SwiftUI

struct ExpandedIslandView: View {
    let state: ThreatActivityAttributes.ContentState
    let isStale: Bool

    var body: some View {
        HStack(spacing: 10) {
            ThreatBadge(level: state.level, isStale: isStale)
            ThreatMessage(state: state)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            AppShieldMark()
                .frame(width: 34, height: 28)
        }
        // Keeps the badge clear of the island's rounded corners, which clip the content.
        .padding(.horizontal, 4)
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}
