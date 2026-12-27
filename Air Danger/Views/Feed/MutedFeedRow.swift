import SwiftUI

struct MutedFeedRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        FeedRow(tile: IconTile(symbol: "bell.slash", color: .secondary)) {
            Text(tr("Сповіщення тимчасово вимкнені"))
        } accessory: {
            Button(tr("Увімкнути")) {
                Task { await model.setMuted(false) }
            }
            .buttonStyle(.borderless)
            .font(.subheadline)
            .foregroundStyle(.tint)
        } details: {
            EmptyView()
        }
    }
}

#Preview {
    List {
        MutedFeedRow()
            .feedRowInsets()
    }
    .feedListStyle()
    .environment(AppModel.shared)
}
