import UserNotifications
import AppKit

enum NotificationManager {

    static func requestAuthorization() {
        UNUserNotificationCenter.current()
            .requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func post(savedTo url: URL) {
        let content = UNMutableNotificationContent()
        content.title = "Screenshot saved"
        content.body = url.lastPathComponent
        content.sound = .default
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    static func post(uploadSuccess url: URL) {
        let content = UNMutableNotificationContent()
        content.title = "Uploaded!"
        content.body = url.absoluteString
        content.sound = .default

        let request = UNNotificationRequest(identifier: UUID().uuidString,
                                            content: content,
                                            trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    static func post(error: Error) {
        let content = UNMutableNotificationContent()
        content.title = "Upload Failed"
        content.body = error.localizedDescription
        content.sound = .defaultCritical

        let request = UNNotificationRequest(identifier: UUID().uuidString,
                                            content: content,
                                            trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
}
