import SwiftUI
import UIKit
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    var onClose: (() -> Void)? = nil
    @State private var showCategoryManager = false
    @State private var showDeveloperConsole = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Настройки")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                Spacer()
                Button("Готово") { close() }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(store.settings.gradientPreset.accent)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 17)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    gradientSection
                    iconSection
                    themeSection
                    motionSection
                    categoriesSection
                    bankConnectionSection
                    currencySection
                    notificationSection
                    premiumDebugSection
                    developerModeSection
                    signature
                }
                .padding(.horizontal, 18)
                .padding(.top, 9)
                .padding(.bottom, 28)
            }
        }
        .sheet(isPresented: $showCategoryManager) {
            CategoryManagerView()
                .environmentObject(store)
                .presentationDetents([.medium, .large])
                .presentationBackground(.clear)
        }
        .sheet(isPresented: $showDeveloperConsole) {
            DeveloperModeView()
                .environmentObject(store)
                .presentationDetents([.large])
                .presentationBackground(.clear)
        }
    }

    private var gradientSection: some View {
        settingsCard {
            VStack(alignment: .leading, spacing: 13) {
                settingHeading("Цвет фона", subtitle: "Градиент или однотонный фон")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                    ForEach(GradientPreset.allCases) { preset in
                        Button {
                            updateSettings { $0.gradientPreset = preset }
                        } label: {
                            VStack(spacing: 7) {
                                Circle()
                                    .fill(LinearGradient(colors: preset.colors(for: colorScheme), startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 37, height: 37)
                                    .overlay(Circle().strokeBorder(.white.opacity(0.65), lineWidth: 1))
                                    .overlay {
                                        if store.settings.gradientPreset == preset {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 13, weight: .bold))
                                                .foregroundStyle(preset == .orange || preset == .pink ? Color.black.opacity(0.65) : Color.primary)
                                        }
                                    }
                                Text(preset.title)
                                    .font(.system(size: 9, weight: .medium))
                                    .foregroundStyle(store.settings.gradientPreset == preset ? .primary : .secondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var iconSection: some View {
        settingsCard {
            VStack(alignment: .leading, spacing: 11) {
                settingHeading("Цвет иконки", subtitle: "Меняет иконку приложения на экране iPhone")
                ForEach(IconColorMode.allCases) { mode in
                    selectionRow(title: mode.title, selected: store.settings.iconColorMode == mode) {
                        updateSettings { $0.iconColorMode = mode }
                    }
                }
                Text("Для режима «В тон градиента» используются подготовленные варианты иконки под выбранную палитру.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 2)
            }
        }
    }

    private var themeSection: some View {
        settingsCard {
            VStack(alignment: .leading, spacing: 11) {
                settingHeading("Оформление", subtitle: "Тема интерфейса")
                ForEach(AppTheme.allCases) { theme in
                    selectionRow(title: theme.title, selected: store.settings.theme == theme) {
                        updateSettings { $0.theme = theme }
                    }
                }
            }
        }
    }

    private var motionSection: some View {
        settingsCard {
            VStack(alignment: .leading, spacing: 12) {
                settingHeading("Анимации", subtitle: "Эффекты переходов и нажатий")
                Toggle(isOn: Binding(
                    get: { store.settings.animationsEnabled },
                    set: { enabled in updateSettings { $0.animationsEnabled = enabled } }
                )) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Включить анимации")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Полноэкранный переход отчёта и эффект на кнопке добавления расхода")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(store.settings.gradientPreset.accent)
            }
        }
    }

    private var currencySection: some View {
        settingsCard {
            VStack(alignment: .leading, spacing: 11) {
                settingHeading("Валюта", subtitle: "Отображение сумм во всём приложении")
                Menu {
                    ForEach(AppCurrency.allCases) { currency in
                        Button {
                            updateSettings { $0.currency = currency }
                        } label: {
                            if store.settings.currency == currency {
                                Label(currency.title, systemImage: "checkmark")
                            } else {
                                Text(currency.title)
                            }
                        }
                    }
                } label: {
                    HStack {
                        Text(store.settings.currency.title)
                            .font(.system(size: 14, weight: .semibold))
                        Spacer()
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(13)
                    .glassBackground(in: RoundedRectangle(cornerRadius: 13, style: .continuous), tint: store.settings.gradientPreset.accent)
                }
                .accessibilityLabel("Выбрать валюту")
                Text("Смена валюты меняет обозначение и формат сумм, но не конвертирует уже сохранённые значения.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var categoriesSection: some View {
        settingsCard {
            Button {
                showCategoryManager = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(store.settings.gradientPreset.accent)
                        .frame(width: 34, height: 34)
                        .glassBackground(in: RoundedRectangle(cornerRadius: 11, style: .continuous), tint: store.settings.gradientPreset.accent)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Категории")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.primary)
                        Text("Добавление и удаление категорий расходов")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text("\(store.settings.categories.count)")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var bankConnectionSection: some View {
        settingsCard {
            VStack(alignment: .leading, spacing: 11) {
                settingHeading("Банковские счета", subtitle: "Автоматический импорт расходов из банков")

                if store.hasPremiumAccess {
                    Toggle(isOn: Binding(
                        get: { store.settings.bankConnectionEnabled },
                        set: { enabled in updateSettings { $0.bankConnectionEnabled = enabled } }
                    )) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Подключение к банку")
                                .font(.system(size: 14, weight: .semibold))
                            Text("Функция Premium. Подключение банков и импорт операций пока находятся в разработке.")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .tint(store.settings.gradientPreset.accent)
                } else {
                    HStack(alignment: .top, spacing: 11) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(store.settings.gradientPreset.accent)
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Подключение к банку")
                                .font(.system(size: 14, weight: .semibold))
                            Text("Эта функция доступна Premium подписчикам")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                            Text("Автоматический импорт банковских расходов будет доступен после оформления Premium.")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, 5)
                }
            }
        }
    }

    private var notificationSection: some View {
        settingsCard {
            VStack(alignment: .leading, spacing: 13) {
                settingHeading("Уведомления", subtitle: "Напоминания о следующей оплате")
                Toggle(isOn: Binding(
                    get: { store.settings.notificationsEnabled },
                    set: { store.setNotificationsEnabled($0) }
                )) {
                    Text("Получать уведомления")
                        .font(.system(size: 14, weight: .semibold))
                }
                .tint(store.settings.gradientPreset.accent)

                if store.settings.notificationsEnabled {
                    Divider().overlay(.primary.opacity(0.06))

                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("За сколько дней")
                                .font(.system(size: 14, weight: .semibold))
                            Text("Перед датой следующей оплаты")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Stepper("\(store.settings.notificationDays) дн.", value: Binding(
                            get: { store.settings.notificationDays },
                            set: { value in updateSettings { $0.notificationDays = value } }
                        ), in: 1...21)
                        .labelsHidden()
                        Text("\(store.settings.notificationDays) дн.")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .frame(width: 48, alignment: .trailing)
                    }

                    Divider().overlay(.primary.opacity(0.06))

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Для какой важности")
                            .font(.system(size: 14, weight: .semibold))
                        ForEach(NotificationPriority.allCases) { priority in
                            selectionRow(title: priority.title, selected: store.settings.notificationPriority == priority) {
                                updateSettings { $0.notificationPriority = priority }
                            }
                        }
                    }
                } else {
                    Text("Уведомления появятся для расходов с указанной датой списания.")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }


    private var premiumDebugSection: some View {
        settingsCard {
            VStack(alignment: .leading, spacing: 12) {
                settingHeading("Отладка premium", subtitle: "Тестовый доступ ко всем функциям Premium")
                #if DEBUG
                Toggle(isOn: Binding(
                    get: { store.settings.debugPremiumEnabled },
                    set: { enabled in updateSettings { $0.debugPremiumEnabled = enabled } }
                )) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Включить Premium")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Работает только в отладочной сборке и не подтверждает покупку.")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .tint(store.settings.gradientPreset.accent)
                #else
                Toggle(isOn: .constant(false)) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Включить Premium")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Доступно только в Debug-сборке. В релизе Premium определяется подтверждённой подпиской.")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .disabled(true)
                #endif
            }
        }
    }


    private var developerModeSection: some View {
        settingsCard {
            VStack(alignment: .leading, spacing: 11) {
                settingHeading("Режим разработчика", subtitle: "Техническая информация и диагностическая консоль")
                Text(store.settings.developerModeEnabled
                     ? "Режим разработчика активирован."
                     : "Раздел доступен после активации режима в редакторе нового расхода.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if store.settings.developerModeEnabled {
                    Button {
                        showDeveloperConsole = true
                    } label: {
                        Label("Открыть режим разработчика", systemImage: "terminal")
                            .font(.system(size: 14, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(store.settings.gradientPreset.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(store.settings.gradientPreset.accent)
                    Button("Выключить режим разработчика", role: .destructive) {
                        updateSettings { $0.developerModeEnabled = false }
                    }
                    .font(.system(size: 12, weight: .medium))
                } else {
                    Text("Раздел станет доступен после активации.")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    private var signature: some View {
        HStack(spacing: 4) {
            Text("made by")
                .foregroundStyle(.secondary)
            Link("@iFe1kx", destination: URL(string: "https://t.me/ife1kx")!)
                .foregroundStyle(store.settings.gradientPreset.accent)
                .fontWeight(.semibold)
        }
        .font(.system(size: 12, weight: .medium))
        .frame(maxWidth: .infinity)
        .padding(.top, 6)
    }

    private func settingHeading(_ title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
        }
    }

    private func selectionRow(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 17))
                    .foregroundStyle(selected ? store.settings.gradientPreset.accent : Color.gray.opacity(0.5))
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(16)
        .glassBackground(
            in: RoundedRectangle(cornerRadius: 23, style: .continuous),
            tint: store.settings.gradientPreset.accent
        )
    }

    private func close() {
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }

    private func updateSettings(_ mutation: (inout AppSettings) -> Void) {
        var updated = store.settings
        mutation(&updated)
        store.updateSettings(updated)
    }
}


private struct CategoryManagerView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @State private var categoryName = ""

    private var accent: Color { store.settings.gradientPreset.accent }
    private var cleanedName: String { categoryName.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canAdd: Bool {
        !cleanedName.isEmpty && !store.settings.categories.contains {
            $0.title.localizedCaseInsensitiveCompare(cleanedName) == .orderedSame
        }
    }

    var body: some View {
        ZStack {
            AppGradientBackground(preset: store.settings.gradientPreset)
            VStack(spacing: 0) {
                HStack {
                    Text("Категории")
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                    Spacer()
                    Button("Готово") { dismiss() }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(accent)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 17)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 10) {
                        ForEach(store.settings.categories) { category in
                            HStack(spacing: 11) {
                                Image(systemName: category.symbol)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(accent)
                                    .frame(width: 36, height: 36)
                                    .glassBackground(in: RoundedRectangle(cornerRadius: 12, style: .continuous), tint: accent)
                                Text(category.title)
                                    .font(.system(size: 14, weight: .semibold))
                                Spacer()
                                Button(role: .destructive) {
                                    remove(category)
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.system(size: 14, weight: .medium))
                                        .frame(width: 34, height: 34)
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .disabled(store.settings.categories.count <= 1)
                                .opacity(store.settings.categories.count <= 1 ? 0.35 : 1)
                                .accessibilityLabel("Удалить категорию \(category.title)")
                            }
                            .padding(11)
                            .glassBackground(in: RoundedRectangle(cornerRadius: 17, style: .continuous), tint: accent)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Новая категория")
                                .font(.system(size: 14, weight: .semibold))
                            HStack(spacing: 9) {
                                TextField("Название", text: $categoryName)
                                    .font(.system(size: 14, weight: .medium))
                                    .textInputAutocapitalization(.sentences)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 13)
                                    .glassBackground(in: RoundedRectangle(cornerRadius: 14, style: .continuous), tint: accent)
                                Button {
                                    addCategory()
                                } label: {
                                    Image(systemName: "plus")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.white)
                                        .frame(width: 46, height: 46)
                                        .background(accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .disabled(!canAdd)
                                .opacity(canAdd ? 1 : 0.45)
                            }
                            Text("Удаление категории не удаляет уже сохранённые расходы — их записи сохранят название прежней категории.")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(15)
                        .glassBackground(in: RoundedRectangle(cornerRadius: 18, style: .continuous), tint: accent)
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 24)
                }
            }
        }
    }

    private func addCategory() {
        guard canAdd else { return }
        var updated = store.settings
        updated.categories.append(ExpenseCategory(id: UUID().uuidString.lowercased(), title: cleanedName, symbol: "tag"))
        store.updateSettings(updated)
        categoryName = ""
    }

    private func remove(_ category: ExpenseCategory) {
        guard store.settings.categories.count > 1 else { return }
        var updated = store.settings
        updated.categories.removeAll { $0.id == category.id }
        store.updateSettings(updated)
    }
}


@MainActor
private struct DeveloperModeView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var diagnostics = DeveloperDiagnostics.shared
    @State private var snapshotText = ""

    private var exportText: String {
        snapshotText + "\n\nConsole:\n" + diagnostics.entries.joined(separator: "\n")
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Режим разработчика")
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                Spacer()
                Button("Готово") { dismiss() }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(store.settings.gradientPreset.accent)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Техническая информация")
                        .font(.system(size: 15, weight: .semibold))
                    Text(snapshotText)
                        .font(.system(size: 10, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .glassBackground(in: RoundedRectangle(cornerRadius: 15, style: .continuous), tint: store.settings.gradientPreset.accent)

                    HStack {
                        Text("Консоль")
                            .font(.system(size: 15, weight: .semibold))
                        Spacer()
                        Text("\(diagnostics.entries.count) записей")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        if diagnostics.entries.isEmpty {
                            Text("Записей пока нет.")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        } else {
                            ForEach(Array(diagnostics.entries.enumerated()), id: \.offset) { item in
                                Text(item.element)
                                    .font(.system(size: 10, design: .monospaced))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .padding(12)
                    .glassBackground(in: RoundedRectangle(cornerRadius: 15, style: .continuous), tint: store.settings.gradientPreset.accent)
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            }

            HStack(spacing: 10) {
                Button {
                    UIPasteboard.general.string = exportText
                } label: {
                    Label("Скопировать консоль", systemImage: "doc.on.doc")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(store.settings.gradientPreset.accent, in: Capsule())
                        .foregroundStyle(.white)
                }
                .buttonStyle(.plain)

                Button(role: .destructive) {
                    diagnostics.clear()
                } label: {
                    Text("Очистить")
                        .font(.system(size: 13, weight: .semibold))
                        .padding(.horizontal, 17)
                        .padding(.vertical, 13)
                        .background(Color.red.opacity(0.10), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
        }
        .task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            let authorization: String
            switch settings.authorizationStatus {
            case .notDetermined: authorization = "notDetermined"
            case .denied: authorization = "denied"
            case .authorized: authorization = "authorized"
            case .provisional: authorization = "provisional"
            case .ephemeral: authorization = "ephemeral"
            @unknown default: authorization = "unknown"
            }
            snapshotText = diagnostics.snapshot(store: store) + "\\nNotification authorization: \\(authorization)"
        }
    }
}
