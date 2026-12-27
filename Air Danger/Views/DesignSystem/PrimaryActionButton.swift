import SwiftUI

struct PrimaryActionButton: View {
    let title: String
    var isBusy = false
    let action: () -> Void

    var body: some View {
        Button {
            // Not `.disabled`: a busy button keeps its color.
            if !isBusy { action() }
        } label: {
            BusyLabel(title: title, isBusy: isBusy)
                .font(.headline)
                .tint(.white)
                .animation(Motion.fade, value: isBusy)
                .frame(maxWidth: .infinity)
        }
        .prominentButtonStyle()
        .controlSize(.large)
        .accessibilityRespondsToUserInteraction(!isBusy)
    }
}

#Preview {
    VStack {
        PrimaryActionButton(title: "Open in Telegram") {}
        PrimaryActionButton(title: "Continue", isBusy: true) {}
    }
    .padding()
}
