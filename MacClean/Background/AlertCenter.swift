import AppKit
import CleanCore
import UserNotifications

final class AlertCenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = AlertCenter()
    private nonisolated static let destinationKey = "destination"

    var open: (SidebarDestination) -> Void = { _ in }

    func activate() {
        UNUserNotificationCenter.current().delegate = self
    }

    func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    func isUndetermined() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .notDetermined
    }

    func isDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    func post(_ identifier: String, title: LocalizedStringResource, body: LocalizedStringResource, opening destination: SidebarDestination) async {
        let locale = AppLanguage.stored.locale
        let content = UNMutableNotificationContent()
        content.title = title.resolved(in: locale)
        content.body = body.resolved(in: locale)
        content.userInfo = [Self.destinationKey: destination.rawValue]
        try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: identifier, content: content, trigger: nil))
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let value = response.notification.request.content.userInfo[Self.destinationKey] as? Int
        await MainActor.run {
            guard let destination = value.flatMap(SidebarDestination.init(rawValue:)) else { return }
            open(destination)
        }
    }
}
