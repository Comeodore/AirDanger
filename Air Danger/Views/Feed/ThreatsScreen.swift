import SwiftUI

struct ThreatsScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        feed
            .tabTitle(tr("Загрози"))
            .refreshable { await model.refreshAlerts() }
    }

    @ViewBuilder
    private var feed: some View {
        switch model.alertsFeed {
        case .loading:
            FeedPlaceholder()
        case .unavailable:
            FeedUnavailableView()
        case .loaded(let alerts):
            TimelineView(.everyMinute) { _ in
                FeedList(alerts: alerts, now: .now)
            }
        }
    }
}

#Preview {
    NavigationStack {
        ThreatsScreen()
    }
    .environment(AppModel.shared)
}
