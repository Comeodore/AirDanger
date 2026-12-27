import SwiftUI

struct FeedUnavailableView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        // A scroll view, so pull to refresh works too.
        ScrollView {
            ContentUnavailableView {
                Label(tr("Немає з’єднання"), systemImage: "wifi.slash")
            } description: {
                Text(tr("Перевірте з’єднання й спробуйте ще раз."))
            } actions: {
                RetryButton(isBusy: model.isRefreshing) { await model.refreshAlerts() }
            }
            .containerRelativeFrame(.vertical)
        }
        .background(Color(.systemGroupedBackground))
    }
}
