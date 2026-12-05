import Foundation
import UserNotifications

final class NotificationManager {
    private let center = UNUserNotificationCenter.current()
    private let identifierPrefix = "fynetrack.expense."

    func requestAuthorization(completion: @escaping (Bool) -> Void) {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            completion(granted)
        }
    }

    func schedule(expenses: [Expense], settings: AppSettings) {
        center.getPendingNotificationRequests { [weak self] requests in
            guard let self else { return }
            let oldIdentifiers = requests
                .map(\.identifier)
                .filter { $0.hasPrefix(self.identifierPrefix) }
            self.center.removePendingNotificationRequests(withIdentifiers: oldIdentifiers)

            guard settings.notificationsEnabled else { return }

            let calendar = Calendar.current
            let now = Date()
            let eligible = expenses
                .filter { $0.nextPaymentDate != nil && settings.notificationPriority.includes($0.importance) }
                .sorted { ($0.nextPaymentDate ?? .distantFuture) < ($1.nextPaymentDate ?? .distantFuture) }
                .prefix(60)

            for expense in eligible {
                guard let dueDate = expense.nextPaymentDate,
                      let reminderDay = calendar.date(byAdding: .day, value: -settings.notificationDays, to: calendar.startOfDay(for: dueDate)) else {
                    continue
                }

                var components = calendar.dateComponents([.year, .month, .day], from: reminderDay)
                components.hour = 9
                components.minute = 0
                guard let reminderDate = calendar.date(from: components), reminderDate > now else { continue }

                let content = UNMutableNotificationContent()
                content.title = "Скоро списание"
                content.body = "Через \(settings.notificationDays) дн. оплата «\(expense.title)» — \(MoneyFormatter.string(fromCents: expense.amountCents))."
                content.sound = .default

                let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "\(self.identifierPrefix)\(expense.id.uuidString)",
                    content: content,
                    trigger: trigger
                )
                self.center.add(request)
            }
        }
    }

    func cancelAll() {
        center.getPendingNotificationRequests { [weak self] requests in
            guard let self else { return }
            let identifiers = requests.map(\.identifier).filter { $0.hasPrefix(self.identifierPrefix) }
            self.center.removePendingNotificationRequests(withIdentifiers: identifiers)
        }
    }
}
