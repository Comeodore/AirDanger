import SwiftUI

struct LoadMoreRow: View {
    let lastAlertID: Int?

    @Environment(AppModel.self) private var model

    var body: some View {
        Group {
            if model.loadMoreFailed {
                VStack(spacing: 8) {
                    Text(tr("Не вдалося завантажити старіші сигнали."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    RetryButton(isBusy: false) { await model.loadMoreAlerts() }
                        .buttonStyle(.borderless)
                        .font(.subheadline)
                }
            } else {
                ProgressView()
                    // A new page can end in view: a new identity makes it appear, and load, again.
                    .id(lastAlertID)
                    // Not `.task`: scrolling away would cancel the request and count as a failure.
                    .onAppear { Task { await model.loadMoreAlerts() } }
            }
        }
        .frame(maxWidth: .infinity)
        .listRowBackground(Color.clear)
    }
}
