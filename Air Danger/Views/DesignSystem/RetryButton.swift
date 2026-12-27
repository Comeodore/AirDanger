import SwiftUI

struct RetryButton: View {
    let isBusy: Bool
    let action: () async -> Void

    var body: some View {
        Button {
            Task { await action() }
        } label: {
            BusyLabel(title: tr("Повторити"), isBusy: isBusy)
        }
        .disabled(isBusy)
    }
}

#Preview {
    VStack(spacing: 16) {
        RetryButton(isBusy: false) {}
        RetryButton(isBusy: true) {}
    }
    .buttonStyle(.bordered)
}
