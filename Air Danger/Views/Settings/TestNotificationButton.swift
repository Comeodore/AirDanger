import SwiftUI

struct TestNotificationButton: View {
    private enum Phase {
        case idle
        case sending
        case sent
    }

    private static let resultDuration: Duration = .seconds(2.5)

    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var phase = Phase.idle
    @State private var isDenied = false
    @State private var isFailed = false

    var body: some View {
        Button {
            guard phase == .idle else { return }
            phase = .sending
            Task { await send() }
        } label: {
            HStack {
                Text(tr("Надіслати тестове сповіщення"))
                Spacer()
                indicator
            }
        }
        .motion(Motion.tap, value: phase)
        .sensoryFeedback(.success, trigger: phase) { _, new in new == .sent }
        .sensoryFeedback(.error, trigger: isDenied || isFailed) { _, new in new }
        .alert(tr("Сповіщення вимкнені"), isPresented: $isDenied) {
            Button(tr("Не зараз"), role: .cancel) {}
            Button(tr("Відкрити параметри")) { openURL(.notificationSettings) }
        } message: {
            Text(tr("Увімкніть сповіщення й спробуйте ще раз."))
        }
        .alert(tr("Не вдалося надіслати"), isPresented: $isFailed) {
        } message: {
            Text(tr("Спробуйте ще раз."))
        }
    }

    @ViewBuilder
    private var indicator: some View {
        switch phase {
        case .idle:
            EmptyView()
        case .sending:
            ProgressView()
        case .sent:
            Image(systemName: "checkmark")
                .foregroundStyle(Color.secondary)
                .accessibilityLabel(tr("Надіслано"))
                .transition(.symbolEffect(.appear))
        }
    }

    private func send() async {
        switch await model.sendTestNotification() {
        case .sent:
            phase = .sent
            try? await Task.sleep(for: Self.resultDuration)
        case .denied:
            isDenied = true
        case .failed:
            isFailed = true
        }
        phase = .idle
    }
}

#Preview {
    Form {
        TestNotificationButton()
    }
    .environment(AppModel.shared)
}
