import Foundation
import SwiftUI

@MainActor
final class AppStore: ObservableObject {
    @Published private(set) var expenses: [Expense] = []
    @Published private(set) var actualExpenses: [Expense] = []
    @Published private(set) var settings = AppSettings()
    
    
    @Published private(set) var hasVerifiedPremiumEntitlement = false

    var hasPremiumAccess: Bool {
        PremiumAccessPolicy.hasAccess(
            verifiedEntitlement: hasVerifiedPremiumEntitlement,
            debugOverride: settings.debugPremiumEnabled
        )
    }

    
    var isBankConnectionEnabled: Bool {
        hasPremiumAccess && settings.bankConnectionEnabled
    }

    private let expensesKey = "FyneTrack.expenses.v1"
    private let actualExpensesKey = "FyneTrack.actualExpenses.v1"
    private let settingsKey = "FyneTrack.settings.v1"
    private let notificationManager = NotificationManager()

    init() {
        load()
    }

    func addOrUpdate(_ expense: Expense, isActual: Bool = false) {
        if isActual {
            if let index = actualExpenses.firstIndex(where: { $0.id == expense.id }) {
                actualExpenses[index] = expense
            } else {
                actualExpenses.append(expense)
            }
            persistActualExpenses()
        } else {
            if let index = expenses.firstIndex(where: { $0.id == expense.id }) {
                expenses[index] = expense
            } else {
                expenses.append(expense)
            }
            persistExpenses()
            refreshNotifications()
        }
    }

    func delete(_ expense: Expense, isActual: Bool = false) {
        if isActual {
            actualExpenses.removeAll { $0.id == expense.id }
            persistActualExpenses()
        } else {
            expenses.removeAll { $0.id == expense.id }
            persistExpenses()
            refreshNotifications()
        }
    }

    func updateSettings(_ updated: AppSettings) {
        var safe = updated
        safe.notificationDays = min(max(safe.notificationDays, 1), 21)
        if safe.categories.isEmpty { safe.categories = ExpenseCategory.defaultCategories }
        settings = safe
        UserDefaults.standard.set(safe.currency.rawValue, forKey: "FyneTrack.currencyCode")
        persistSettings()
        refreshNotifications()
    }

    
    
    func applyVerifiedPremiumEntitlement(_ isActive: Bool) {
        hasVerifiedPremiumEntitlement = isActive
    }

    func setNotificationsEnabled(_ enabled: Bool) {
        guard enabled else {
            settings.notificationsEnabled = false
            persistSettings()
            notificationManager.cancelAll()
            return
        }

        notificationManager.requestAuthorization { [weak self] granted in
            DispatchQueue.main.async {
                guard let self else { return }
                self.settings.notificationsEnabled = granted
                self.persistSettings()
                self.refreshNotifications()
            }
        }
    }

    func refreshNotifications() {
        if settings.notificationsEnabled {
            notificationManager.schedule(expenses: expenses, settings: settings)
        } else {
            notificationManager.cancelAll()
        }
    }

    private func load() {
        let decoder = JSONDecoder()
        if let data = UserDefaults.standard.data(forKey: expensesKey),
           let decoded = try? decoder.decode([Expense].self, from: data) {
            expenses = decoded
        }
        if let data = UserDefaults.standard.data(forKey: actualExpensesKey),
           let decoded = try? decoder.decode([Expense].self, from: data) {
            actualExpenses = decoded
        }
        if let data = UserDefaults.standard.data(forKey: settingsKey),
           let decoded = try? decoder.decode(AppSettings.self, from: data) {
            settings = decoded
            UserDefaults.standard.set(settings.currency.rawValue, forKey: "FyneTrack.currencyCode")
            settings.notificationDays = min(max(settings.notificationDays, 1), 21)
            if settings.categories.isEmpty { settings.categories = ExpenseCategory.defaultCategories }
        }
    }

    private func persistExpenses() {
        guard let data = try? JSONEncoder().encode(expenses) else { return }
        UserDefaults.standard.set(data, forKey: expensesKey)
    }

    private func persistActualExpenses() {
        guard let data = try? JSONEncoder().encode(actualExpenses) else { return }
        UserDefaults.standard.set(data, forKey: actualExpensesKey)
    }

    private func persistSettings() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        UserDefaults.standard.set(data, forKey: settingsKey)
    }
}
