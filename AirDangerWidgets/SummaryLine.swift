import SwiftUI

struct SummaryLine: View {
    let state: ThreatActivityAttributes.ContentState

    var body: some View {
        Text(state.summary)
            .font(.caption)
            .foregroundStyle(.white.opacity(0.6))
            .lineLimit(1)
    }
}
