import SwiftUI

struct AllowNotificationsButton: View {
    let title: String

    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        Button(title) {
            // On a restored iPhone the app is onboarded, but iOS has not asked yet.
            if model.notificationAccess == .undetermined {
                Task { await model.requestNotificationAccess() }
            } else {
                openURL(.notificationSettings)
            }
        }
    }
}

#Preview {
    AllowNotificationsButton(title: "Turn on")
        .environment(AppModel.shared)
}
