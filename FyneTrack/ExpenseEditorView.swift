import SwiftUI
import UIKit

struct ExpenseEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var store: AppStore

    let expense: Expense?
    let isActual: Bool
    let onSave: (Expense) -> Void
    let onDelete: () -> Void
    let onClose: (() -> Void)?

    @State private var title: String
    @State private var amountText: String
    @State private var hasPaymentDate: Bool
    @State private var paymentDate: Date
    @State private var importance: Int
    @State private var category: ExpenseCategory
    @State private var showDeleteConfirmation = false
    @FocusState private var amountFocused: Bool

    init(
        expense: Expense?,
        isActual: Bool = false,
        onSave: @escaping (Expense) -> Void,
        onDelete: @escaping () -> Void,
        onClose: (() -> Void)? = nil
    ) {
        self.expense = expense
        self.isActual = isActual
        self.onSave = onSave
        self.onDelete = onDelete
        self.onClose = onClose
        _title = State(initialValue: expense?.title ?? "")
        _amountText = State(initialValue: Self.editableAmount(expense?.amountCents ?? 0))
        _hasPaymentDate = State(initialValue: isActual || expense?.nextPaymentDate != nil)
        _paymentDate = State(initialValue: expense?.nextPaymentDate ?? .now)
        _importance = State(initialValue: expense?.importance ?? 2)
        _category = State(initialValue: expense?.category ?? .other)
    }

    private var parsedAmount: Int64? {
        MoneyFormatter.cents(from: amountText)
    }

    private var isDeveloperActivation: Bool {
        expense == nil && importance == 3 && parsedAmount == 553_407_800
    }

    private var canSave: Bool {
        isDeveloperActivation || (!title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && parsedAmount != nil)
    }

    private var accent: Color { store.settings.gradientPreset.accent }

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    amountSection
                    nameSection
                    dateSection
                    importanceSection
                    categorySection

                    if expense != nil {
                        Button(role: .destructive) {
                            showDeleteConfirmation = true
                        } label: {
                            Label("Удалить расход", systemImage: "trash")
                                .font(.system(size: 14, weight: .semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(Color.red.opacity(0.09), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 2)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
                .padding(.bottom, 26)
            }
            .scrollDismissesKeyboard(.interactively)

            saveButton
                .padding(.horizontal, 22)
                .padding(.top, 10)
                .padding(.bottom, 18)
                .glassBackground(in: Rectangle(), tint: accent, elevated: false)
        }
        .foregroundStyle(.primary)
        .overlay {
            if showDeleteConfirmation {
                ZStack {
                    Color.black.opacity(0.28).ignoresSafeArea()
                        .onTapGesture { withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { showDeleteConfirmation = false } }
                    VStack(spacing: 13) {
                        Image(systemName: "trash.circle.fill").font(.system(size: 34)).foregroundStyle(.red)
                        Text("Удалить расход?").font(.system(size: 17, weight: .bold, design: .rounded))
                        Text("Запись «\(expense?.title ?? "")» будет удалена.")
                            .font(.system(size: 13)).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        HStack(spacing: 10) {
                            Button("Отмена") { withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { showDeleteConfirmation = false } }
                                .frame(maxWidth: .infinity).padding(.vertical, 12).background(Color.primary.opacity(0.07), in: Capsule())
                            Button("Удалить", role: .destructive) { onDelete(); close() }
                                .frame(maxWidth: .infinity).padding(.vertical, 12).background(Color.red.opacity(0.12), in: Capsule())
                        }
                        .font(.system(size: 14, weight: .semibold))
                    }
                    .padding(22).frame(maxWidth: 310)
                    .glassBackground(
                        in: RoundedRectangle(cornerRadius: 25, style: .continuous),
                        tint: accent
                    )
                    .shadow(color: .black.opacity(0.18), radius: 28, y: 12)
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
                }
                .zIndex(5)
            }
        }
        .animation(.spring(response: 0.32, dampingFraction: 0.86), value: showDeleteConfirmation)
        .onAppear {
            if !store.settings.categories.contains(where: { $0.id == category.id }), expense == nil {
                category = store.settings.categories.first ?? .other
            }
        }
    }

    private var header: some View {
        HStack {
            Button("Отмена") { close() }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)

            Spacer()

            Text(expense == nil ? "Новый расход" : "Редактирование")
                .font(.system(size: 17, weight: .semibold, design: .rounded))

            Spacer()

            Button("Готово") { save() }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(canSave ? accent : Color.gray)
                .disabled(!canSave)
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 17)
        .glassBackground(in: Rectangle(), tint: accent, elevated: false)
        .overlay(alignment: .bottom) {
            Rectangle().fill(.primary.opacity(0.06)).frame(height: 0.5)
        }
    }

    private var amountSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionLabel("СУММА")
            HStack(alignment: .firstTextBaseline, spacing: 9) {
                TextField("0,00", text: $amountText)
                    .font(.system(size: 35, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .keyboardType(.decimalPad)
                    .focused($amountFocused)
                    .submitLabel(.done)
                    .onSubmit { amountFocused = false }
                Text(store.settings.currency.symbol)
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 17)
            .padding(.vertical, 14)
            .glassBackground(in: RoundedRectangle(cornerRadius: 20, style: .continuous), tint: accent)
        }
    }

    private var nameSection: some View {
        VStack(alignment: .leading, spacing: 9) {
            sectionLabel("НАИМЕНОВАНИЕ")
            TextField("Например, Интернет", text: $title)
                .font(.system(size: 16, weight: .medium))
                .textInputAutocapitalization(.sentences)
                .padding(.horizontal, 16)
                .padding(.vertical, 15)
                .glassBackground(in: RoundedRectangle(cornerRadius: 17, style: .continuous), tint: accent)
        }
    }

    private var dateSection: some View {
        VStack(alignment: .leading, spacing: 11) {
            sectionLabel(isActual ? "ДАТА РАСХОДА" : "ДАТА СПИСАНИЯ")

            if isActual {
                DatePicker("Когда потрачено", selection: $paymentDate, displayedComponents: .date)
                    .datePickerStyle(.compact)
                    .tint(accent)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .glassBackground(in: RoundedRectangle(cornerRadius: 16, style: .continuous), tint: accent)
            } else {
                Toggle(isOn: $hasPaymentDate) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Указать дату")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Можно оставить пустой")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
                .tint(accent)

                if hasPaymentDate {
                    DatePicker("Следующая оплата", selection: $paymentDate, displayedComponents: .date)
                        .datePickerStyle(.compact)
                        .tint(accent)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .glassBackground(in: RoundedRectangle(cornerRadius: 16, style: .continuous), tint: accent)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
        .animation(.snappy(duration: 0.22), value: hasPaymentDate)
    }

    private var importanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("ВАЖНОСТЬ")
            HStack(spacing: 8) {
                importanceOption(number: 1, title: "Необязательный", subtitle: "Можно отложить")
                importanceOption(number: 2, title: "Желательный", subtitle: "Лучше оплатить")
                importanceOption(number: 3, title: "Обязательный", subtitle: "Нужно оплатить")
            }
        }
    }

    private func importanceOption(number: Int, title: String, subtitle: String) -> some View {
        let selected = importance == number
        return Button {
            importance = number
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                Text(subtitle)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .frame(maxWidth: .infinity, minHeight: 91, alignment: .leading)
            .padding(.horizontal, 9)
            .padding(.vertical, 10)
            .glassBackground(
                in: RoundedRectangle(cornerRadius: 15, style: .continuous),
                tint: selected ? accent : nil
            )
            .overlay {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .strokeBorder(selected ? accent.opacity(0.72) : Color.white.opacity(0.20), lineWidth: selected ? 1.1 : 0.7)
            }
        }
        .buttonStyle(.plain)
    }

    private var availableCategories: [ExpenseCategory] {
        var result = store.settings.categories
        if let expense, !result.contains(where: { $0.id == expense.category.id }) {
            result.append(expense.category)
        }
        return result
    }

    private var categorySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("ТИП РАСХОДА")
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                ForEach(availableCategories) { item in
                    let selected = category == item
                    Button {
                        category = item
                    } label: {
                        HStack(spacing: 9) {
                            Image(systemName: item.symbol)
                                .font(.system(size: 15, weight: .semibold))
                            Text(item.title)
                                .font(.system(size: 13, weight: .semibold))
                            Spacer(minLength: 0)
                            if selected {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 13))
                            }
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 13)
                        .glassBackground(
                            in: RoundedRectangle(cornerRadius: 15, style: .continuous),
                            tint: selected ? accent : nil
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .strokeBorder(selected ? accent.opacity(0.68) : Color.white.opacity(0.20), lineWidth: selected ? 1.0 : 0.7)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var saveButton: some View {
        WaveActionButton(
            action: save,
            height: 60,
            isDisabled: !canSave,
            animationsEnabled: store.settings.animationsEnabled && expense == nil && !isDeveloperActivation
        ) {
            HStack(spacing: 9) {
                Image(systemName: expense == nil ? "plus" : "checkmark")
                Text(isDeveloperActivation ? "Включить режим разработчика" : (expense == nil ? "Добавить расход" : "Сохранить изменения"))
            }
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 18)
            .frame(height: 60)
            .background(canSave ? accent : Color.gray.opacity(0.55), in: Capsule())
        }
    }

    private func sectionLabel(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 10, weight: .bold))
            .tracking(1.5)
            .foregroundStyle(.secondary)
    }

    private func save() {
        if isDeveloperActivation {
            var updated = store.settings
            updated.developerModeEnabled = true
            store.updateSettings(updated)
            DeveloperDiagnostics.shared.record("DeveloperMode", "Activation code accepted; expense creation cancelled")
            close()
            return
        }
        guard canSave, let amount = parsedAmount else { return }
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let saved = Expense(
            id: expense?.id ?? UUID(),
            title: trimmedTitle,
            amountCents: amount,
            nextPaymentDate: (isActual || hasPaymentDate) ? Calendar.current.startOfDay(for: paymentDate) : nil,
            importance: importance,
            category: category,
            createdAt: expense?.createdAt ?? .now,
            source: expense?.source ?? .manual,
            bankTransactionID: expense?.bankTransactionID
        )
        onSave(saved)
        close()
    }

    private func close() {
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }

    private static func editableAmount(_ cents: Int64) -> String {
        guard cents > 0 else { return "" }
        let whole = cents / 100
        let fraction = cents % 100
        return fraction == 0 ? String(whole) : "\(whole),\(String(format: "%02lld", fraction))"
    }
}
