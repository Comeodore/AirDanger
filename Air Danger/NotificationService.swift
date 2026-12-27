import os
import UIKit
import UserNotifications

enum NotificationAccess: Equatable {
    case undetermined
    case denied
    case withoutCritical
    case full

    var isAuthorized: Bool { self == .withoutCritical || self == .full }
}

protocol NotificationService {
    func access() async -> NotificationAccess
    func requestAccess() async -> NotificationAccess
    func registerForPushes()
    func deliver(_ content: UNNotificationContent, id: String) async throws
    func withdraw(id: String)
}

/// Not used in the app: the server sends these keys, and declaring them keeps them in the catalog.
enum TestPushText {
    static let title: LocalizedStringResource = "Тестове сповіщення"
    static let criticalBody: LocalizedStringResource = "Так виглядатиме сповіщення про підтверджений пуск — воно лунає навіть у беззвучному режимі та в «Не турбувати»."
    static let ordinaryBody: LocalizedStringResource = "Так виглядатиме сповіщення про підтверджений пуск — з гучністю дзвінка."
}

struct SystemNotificationService: NotificationService {
    private static let logger = Logger(subsystem: "comeodore.airdanger", category: "notifications")

    private var center: UNUserNotificationCenter { .current() }

    func access() async -> NotificationAccess {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined:
            return .undetermined
        case .authorized, .provisional:
            return settings.criticalAlertSetting == .enabled ? .full : .withoutCritical
        case .denied, .ephemeral:
            return .denied
        @unknown default:
            return .denied
        }
    }

    func requestAccess() async -> NotificationAccess {
        let options: UNAuthorizationOptions = [.alert, .sound, .badge]
        do {
            _ = try await center.requestAuthorization(options: options.union(.criticalAlert))
        } catch {
            Self.logger.error("critical alert authorization failed: \(error)")
            _ = try? await center.requestAuthorization(options: options)
        }
        return await access()
    }

    func registerForPushes() {
        UIApplication.shared.registerForRemoteNotifications()
    }

    func deliver(_ content: UNNotificationContent, id: String) async throws {
        try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }

    func withdraw(id: String) {
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
    }
}
