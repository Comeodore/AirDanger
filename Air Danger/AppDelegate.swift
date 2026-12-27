import os
import UIKit
import UserNotifications

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    private let logger = Logger(subsystem: "comeodore.airdanger", category: "push")

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        Task { await AppModel.shared.handleDeviceToken(deviceToken) }
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        logger.error("remote notifications registration failed: \(error)")
        AppModel.shared.handlePushRegistrationFailure()
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        if notification.request.content.userInfo["preview"] != nil {
            return [.sound]
        }
        if notification.request.content.userInfo["test"] == nil {
            AppModel.shared.refreshAfterPush(of: notification.alertDate)
            // The server may not know yet that notifications are off.
            if AppModel.shared.isMuted { return [] }
        }
        return [.banner, .sound, .list]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard response.notification.request.content.userInfo["test"] == nil else { return }
        AppModel.shared.showThreats()
        AppModel.shared.refreshAfterPush(of: response.notification.alertDate)
    }
}

private extension UNNotification {
    @MainActor var alertDate: Date? {
        (request.content.userInfo["ts"] as? String).flatMap { APIClient.date(from: $0) }
    }
}
