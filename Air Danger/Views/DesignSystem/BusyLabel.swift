import SwiftUI

struct BusyLabel: View {
    let title: String
    let isBusy: Bool

    var body: some View {
        Text(title)
            .opacity(isBusy ? 0 : 1)
            .overlay {
                if isBusy { ProgressView() }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
    }
}

#Preview {
    VStack(spacing: 16) {
        BusyLabel(title: "Try again", isBusy: false)
        BusyLabel(title: "Try again", isBusy: true)
    }
}
