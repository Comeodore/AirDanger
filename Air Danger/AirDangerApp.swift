import SwiftUI

@main
struct AirDangerApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model = AppModel.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .appTheme(model.theme)
                .dynamicTypeSize(.large)
                .onOpenURL { model.handleDeepLink($0) }
                .task(id: model.onboarded) {
                    guard model.onboarded else { return }
                    model.registerForPushes()
                    model.watchLiveActivityTokens()
                }
        }
    }
}
