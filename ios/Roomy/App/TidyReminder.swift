import Foundation
import UserNotifications

/// The opt-in Sunday reminder: one local notification at 10 in the morning every Sunday, set on the phone.
/// Nothing is sent from a server. Tapping it opens the Sunday tidy.
enum TidyReminder {
    static let id = "roomy.sundayTidy"
    static let hour = 10

    /// Asks for permission the first time, then schedules the weekly reminder. Returns false when
    /// notifications are off for Roomy, so the switch can go back off and say why.
    static func enable() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted else { return false }
        let content = UNMutableNotificationContent()
        content.title = "Sunday tidy"
        content.body = "Take two minutes to clear this week's screenshots and look-alikes."
        content.sound = .default
        content.userInfo = ["link": RoomyLink.tidy.url.absoluteString]
        var when = DateComponents()
        when.weekday = 1
        when.hour = hour
        when.minute = 0
        let trigger = UNCalendarNotificationTrigger(dateMatching: when, repeats: true)
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            return true
        } catch {
            return false
        }
    }

    static func disable() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [id])
    }
}

/// Opens the screen a Roomy notification points to when it's tapped, and shows it as a banner when Roomy is open.
final class NotificationRouter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationRouter()

    func connect() { UNUserNotificationCenter.current().delegate = self }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let raw = response.notification.request.content.userInfo["link"] as? String
        if let raw, let url = URL(string: raw), let link = RoomyLink(url: url) {
            Task { @MainActor in LinkRouter.shared.pending = link }
        }
        completionHandler()
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
