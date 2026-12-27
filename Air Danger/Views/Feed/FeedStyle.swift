import SwiftUI

extension View {
    func feedListStyle() -> some View {
        listStyle(.insetGrouped)
            .listSectionSpacing(10)
            .environment(\.defaultMinListRowHeight, 0)
            .readableContentMargins()
            .hardTopScrollEdge()
    }

    func feedRowInsets() -> some View {
        let insets = EdgeInsets(top: 11, leading: 16, bottom: 11, trailing: 16)
        return listRowInsets(insets)
            .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] - insets.leading }
            .alignmentGuide(.listRowSeparatorTrailing) { $0[.trailing] + insets.trailing }
    }
}

struct FeedSectionHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.footnote)
            .foregroundStyle(Color(.secondaryLabel))
            .textCase(nil)
    }
}
