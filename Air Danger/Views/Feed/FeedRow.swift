import SwiftUI

struct FeedRow<Title: View, Accessory: View, Details: View>: View {
    let tile: IconTile
    @ViewBuilder let title: Title
    @ViewBuilder let accessory: Accessory
    @ViewBuilder let details: Details

    var body: some View {
        HStack(spacing: 12) {
            tile
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    title
                        .font(.subheadline)
                        .foregroundStyle(Color(.label))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    accessory
                }
                details
            }
            .font(.caption)
            .foregroundStyle(Color(.tertiaryLabel))
        }
        .multilineTextAlignment(.leading)
    }
}
