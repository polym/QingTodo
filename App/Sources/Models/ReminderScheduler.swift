import Foundation
import QingCore
import UserNotifications

/// Keeps pending local notifications in sync with tasks' due dates.
/// Each sync replaces all of this app's due-date reminders with a fresh plan.
@MainActor
enum ReminderScheduler {
    static let identifierPrefix = "due."

    static func sync(_ tasks: [TaskItem], now: Date = .now) async {
        let center = UNUserNotificationCenter.current()
        let plan = ReminderPlan.make(tasks, now: now)

        // Ask for permission the first time there is something to remind about.
        var status = await center.notificationSettings().authorizationStatus
        if status == .notDetermined && !plan.isEmpty {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
            status = await center.notificationSettings().authorizationStatus
        }

        let pending = await center.pendingNotificationRequests()
        let stale = pending.map(\.identifier).filter { $0.hasPrefix(identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: stale)

        guard status == .authorized || status == .provisional else { return }

        for entry in plan {
            let content = UNMutableNotificationContent()
            content.title = entry.task.title
            content.body = entry.task.list.map { "今天截止 · \($0.name)" } ?? "今天截止"
            content.sound = .default

            let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: entry.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            let request = UNNotificationRequest(
                identifier: identifierPrefix + entry.task.id.uuidString,
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }
    }
}
