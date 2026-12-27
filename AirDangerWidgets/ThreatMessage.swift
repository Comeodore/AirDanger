import SwiftUI

struct ThreatMessage: View {
    let state: ThreatActivityAttributes.ContentState

    var body: some View {
        Text(state.displayText)
            .font(.subheadline)
            .foregroundStyle(.white.opacity(state.level == .ended ? 0.6 : 1))
            .lineLimit(2)
    }
}
