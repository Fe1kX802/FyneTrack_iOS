import Foundation
import SwiftUI
import UIKit
import Darwin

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
        DeveloperDiagnostics.shared.record("Lifecycle", "AppStore initialized; expectedCount=\(expenses.count), actualCount=\(actualExpenses.count)")
    }

    func addOrUpdate(_ expense: Expense, isActual: Bool = false) {
        DeveloperDiagnostics.shared.record("Expenses", isActual ? "Actual expense saved" : "Expected expense saved")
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
        DeveloperDiagnostics.shared.record("Expenses", isActual ? "Actual expense deleted" : "Expected expense deleted")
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
        DeveloperDiagnostics.shared.record("Settings", "Application settings updated")
        if settings.developerModeEnabled != updated.developerModeEnabled { DeveloperDiagnostics.shared.record("DeveloperMode", updated.developerModeEnabled ? "Developer mode enabled" : "Developer mode disabled") }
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
        DeveloperDiagnostics.shared.record("Notifications", enabled ? "Notification permission request started" : "Notifications disabled by user")
        guard enabled else {
            settings.notificationsEnabled = false
            persistSettings()
            notificationManager.cancelAll()
            return
        }

        notificationManager.requestAuthorization { [weak self] granted in
            DispatchQueue.main.async {
                guard let self else { return }
                DeveloperDiagnostics.shared.record("Notifications", granted ? "Notification permission granted" : "Notification permission denied")
                self.settings.notificationsEnabled = granted
                self.persistSettings()
                self.refreshNotifications()
            }
        }
    }

    func refreshNotifications() {
        DeveloperDiagnostics.shared.record("Notifications", "Reminder refresh requested; enabled=\(settings.notificationsEnabled)")
        if settings.notificationsEnabled {
            notificationManager.schedule(expenses: expenses, settings: settings)
        } else {
            notificationManager.cancelAll()
        }
    }

    private func load() {
        let decoder = JSONDecoder()
        if let data = UserDefaults.standard.data(forKey: expensesKey) {
            if let decoded = try? decoder.decode([Expense].self, from: data) { expenses = decoded }
            else { DeveloperDiagnostics.shared.record("ERROR:Storage", "Expected expenses JSON decode failed; original UserDefaults payload was left untouched") }
        }
        if let data = UserDefaults.standard.data(forKey: actualExpensesKey) {
            if let decoded = try? decoder.decode([Expense].self, from: data) { actualExpenses = decoded }
            else { DeveloperDiagnostics.shared.record("ERROR:Storage", "Actual expenses JSON decode failed; original UserDefaults payload was left untouched") }
        }
        if let data = UserDefaults.standard.data(forKey: settingsKey) {
            guard let decoded = try? decoder.decode(AppSettings.self, from: data) else {
                DeveloperDiagnostics.shared.record("ERROR:Storage", "Settings JSON decode failed; original UserDefaults payload was left untouched")
                return
            }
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


@MainActor
final class DeveloperDiagnostics: ObservableObject {
    static let shared = DeveloperDiagnostics()
    @Published private(set) var entries: [String] = []
    private let storageKey = "FyneTrack.developerConsole.v1"
    private let maxEntries = 500

    private init() {
        entries = Array((UserDefaults.standard.stringArray(forKey: storageKey) ?? []).suffix(maxEntries))
    }

    func record(_ area: String, _ message: String) {
        let formatter = ISO8601DateFormatter()
        let line = "\(formatter.string(from: Date())) [\(area)] \(message)"
        entries.append(line)
        if entries.count > maxEntries { entries.removeFirst(entries.count - maxEntries) }
        UserDefaults.standard.set(entries, forKey: storageKey)
    }

    func clear() {
        entries.removeAll()
        UserDefaults.standard.removeObject(forKey: storageKey)
    }

    func snapshot(store: AppStore) -> String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "unknown"
        let build = info["CFBundleVersion"] as? String ?? "unknown"
        let minimumOS = info["MinimumOSVersion"] as? String ?? "unknown"
        let device = UIDevice.current
        let hardware = hardwareIdentifier()
        let fileManager = FileManager.default
        let home = NSHomeDirectory()
        let fileSystem = (try? fileManager.attributesOfFileSystem(forPath: home)) ?? [:]
        let freeBytes = (fileSystem[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
        let totalBytes = (fileSystem[.systemSize] as? NSNumber)?.int64Value ?? 0
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
        let modelURL = appSupport?.appendingPathComponent("FyneTrack/Models/Qwen3-0.6B-Q8_0.gguf")
        let modelAttributes = modelURL.flatMap { try? fileManager.attributesOfItem(atPath: $0.path) }
        let modelSize = (modelAttributes?[.size] as? NSNumber)?.int64Value
        let modelState = String(describing: QwenModelManager.shared.state)
        return """
        FyneTrack diagnostic snapshot
        App: \(version) (build \(build))
        Minimum iOS: \(minimumOS)
        Bundle: \(Bundle.main.bundleIdentifier ?? "unknown")
        Device: \(device.model) / \(hardware)
        OS: \(device.systemName) \(device.systemVersion)
        Locale: \(Locale.current.identifier)
        Timezone: \(TimeZone.current.identifier)
        Physical memory: \(ProcessInfo.processInfo.physicalMemory / 1_048_576) MB
        Free storage: \(freeBytes / 1_048_576) MB / \(totalBytes / 1_048_576) MB
        Expected expenses: \(store.expenses.count)
        Actual expenses: \(store.actualExpenses.count)
        Categories: \(store.settings.categories.count)
        Currency: \(store.settings.currency.rawValue)
        Theme: \(store.settings.theme.rawValue)
        Palette: \(store.settings.gradientPreset.rawValue)
        Notifications setting: \(store.settings.notificationsEnabled)
        Developer mode: \(store.settings.developerModeEnabled)
        Premium debug override: \(store.settings.debugPremiumEnabled)
        Verified Premium entitlement: \(store.hasVerifiedPremiumEntitlement)
        Bank connection toggle: \(store.settings.bankConnectionEnabled) (integration is a placeholder)
        Qwen state: \(modelState)
        Qwen model file: \(modelSize.map { "present (\($0) bytes)" } ?? "not found")
        App uptime: \(Int(ProcessInfo.processInfo.systemUptime)) seconds
        Low Power Mode: \(ProcessInfo.processInfo.isLowPowerModeEnabled)
        Thermal state: \(ProcessInfo.processInfo.thermalState)
        """
    }

    private func hardwareIdentifier() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machineCapacity = MemoryLayout.size(ofValue: systemInfo.machine)
        return withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: machineCapacity) {
                String(cString: $0)
            }
        }
    }
}
