import SwiftUI

struct StaleFeedRow: View {
    let now: Date

    @Environment(AppModel.self) private var model

    private var dataAge: String? {
        model.lastRefresh.map { tr("Дані станом на \(KyivTime.moment(of: $0, now: now))") }
    }

    var body: some View {
        let isOffline = model.lastRefreshFailed
        FeedRow(tile: IconTile(symbol: isOffline ? "wifi.slash" : "clock", color: .secondary)) {
            Text(isOffline ? tr("Немає з’єднання") : dataAge ?? "")
        } accessory: {
            RetryButton(isBusy: model.isRefreshing) { await model.refreshAlerts() }
                .buttonStyle(.borderless)
                .font(.subheadline)
                .foregroundStyle(.tint)
        } details: {
            if isOffline, let dataAge {
                Text(dataAge)
            }
        }
    }
}
