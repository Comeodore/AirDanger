import ActivityKit
import SwiftUI
import WidgetKit

struct ThreatActivityWidget: Widget {
    private static let threatsURL = URL(string: "airdanger://threats")

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ThreatActivityAttributes.self) { context in
            LockScreenActivityView(state: context.state, isStale: context.isStale)
                .standardTextSize()
                .widgetURL(Self.threatsURL)
        } dynamicIsland: { context in
            let state = context.state
            let tint = state.level.tint(isStale: context.isStale)
            let symbol = Image(systemName: state.level.symbol)
                .foregroundStyle(tint)
                .accessibilityLabel(state.level.name)
                .standardTextSize()
            return DynamicIsland {
                DynamicIslandExpandedRegion(.center) {
                    ExpandedIslandView(state: state, isStale: context.isStale)
                        .standardTextSize()
                }
            } compactLeading: {
                symbol
            } compactTrailing: {
                AppShieldMark()
                    .frame(height: 18)
            } minimal: {
                symbol
            }
            .keylineTint(tint)
            .widgetURL(Self.threatsURL)
        }
    }
}

private extension View {
    func standardTextSize() -> some View {
        dynamicTypeSize(.large)
    }
}
