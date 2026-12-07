import SwiftUI
import UIKit

private enum ExpenseReportMode: String, CaseIterable, Identifiable {
    case statistics
    case verbal

    var id: String { rawValue }
    var title: String {
        switch self {
        case .statistics: return "Статистика"
        case .verbal: return "Нейроотчет"
        }
    }
}

struct ExpenseReportCategory: Identifiable, Codable {
    let id: String
    let title: String
    let expectedCents: Int64
    let actualCents: Int64
    let differenceCents: Int64
    let expectedCount: Int
    let actualCount: Int

    init(
        id: String,
        title: String,
        expectedCents: Int64,
        actualCents: Int64,
        expectedCount: Int,
        actualCount: Int
    ) {
        self.id = id
        self.title = title
        self.expectedCents = expectedCents
        self.actualCents = actualCents
        self.differenceCents = ExpenseReportStatistics.saturatedDifference(actualCents, expectedCents)
        self.expectedCount = expectedCount
        self.actualCount = actualCount
    }
}

private struct ExpenseReportCategoryAccumulator {
    var title: String
    var expectedCents: Int64 = 0
    var actualCents: Int64 = 0
    var expectedCount = 0
    var actualCount = 0
}

private struct ReportButtonFramePreferenceKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

struct ExpenseReportStatistics: Codable {
    let schemaVersion: Int
    let periodLabel: String
    let periodTitle: String
    let currencyCode: String
    let expectedTotalCents: Int64
    let expectedFullMonthTotalCents: Int64
    let actualTotalCents: Int64
    let differenceCents: Int64
    let expectedCount: Int
    let actualCount: Int
    let isPartialMonth: Bool
    let daysElapsed: Int
    let daysInMonth: Int
    let categories: [ExpenseReportCategory]

    init(
        expectedExpenses: [Expense],
        actualExpenses: [Expense],
        selectedMonth: Date,
        now: Date = .now,
        calendar: Calendar = .current
    ) {
        let monthInterval = calendar.dateInterval(of: .month, for: selectedMonth)
            ?? DateInterval(start: calendar.startOfDay(for: selectedMonth), duration: 31 * 24 * 60 * 60)
        let currentMonth = calendar.isDate(selectedMonth, equalTo: now, toGranularity: .month)
        let today = calendar.startOfDay(for: now)
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today
        let isPartial = currentMonth && now < monthInterval.end
        let comparisonEnd = currentMonth ? min(tomorrow, monthInterval.end) : monthInterval.end

        func expenseDate(_ expense: Expense) -> Date {
            expense.nextPaymentDate ?? expense.createdAt
        }
        func belongsToMonth(_ expense: Expense) -> Bool {
            let date = expenseDate(expense)
            return date >= monthInterval.start && date < monthInterval.end
        }
        func belongsToComparisonPeriod(_ expense: Expense) -> Bool {
            let date = expenseDate(expense)
            return date >= monthInterval.start && date < comparisonEnd
        }

        let monthExpected = expectedExpenses.filter(belongsToMonth)
        let comparedExpected = expectedExpenses.filter(belongsToComparisonPeriod)
        let comparedActual = actualExpenses.filter(belongsToComparisonPeriod)
        let expectedTotal = Self.saturatedSum(comparedExpected.map(\.amountCents))
        let actualTotal = Self.saturatedSum(comparedActual.map(\.amountCents))
        let daysInSelectedMonth = calendar.range(of: .day, in: .month, for: selectedMonth)?.count ?? 30
        let elapsedDays = currentMonth
            ? min(calendar.component(.day, from: now), daysInSelectedMonth)
            : daysInSelectedMonth

        schemaVersion = 2
        periodLabel = String(format: "%04d-%02d", calendar.component(.year, from: selectedMonth), calendar.component(.month, from: selectedMonth))
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "LLLL yyyy"
        periodTitle = formatter.string(from: selectedMonth)
        currencyCode = UserDefaults.standard.string(forKey: "FyneTrack.currencyCode") ?? "RUB"
        expectedTotalCents = expectedTotal
        expectedFullMonthTotalCents = Self.saturatedSum(monthExpected.map(\.amountCents))
        actualTotalCents = actualTotal
        differenceCents = Self.saturatedDifference(actualTotal, expectedTotal)
        expectedCount = comparedExpected.count
        actualCount = comparedActual.count
        isPartialMonth = isPartial
        daysElapsed = elapsedDays
        daysInMonth = daysInSelectedMonth

        var grouped: [String: ExpenseReportCategoryAccumulator] = [:]
        for expense in comparedExpected {
            var item = grouped[expense.category.id] ?? ExpenseReportCategoryAccumulator(title: expense.category.title)
            item.expectedCents = Self.saturatedSum([item.expectedCents, expense.amountCents])
            item.expectedCount += 1
            grouped[expense.category.id] = item
        }
        for expense in comparedActual {
            var item = grouped[expense.category.id] ?? ExpenseReportCategoryAccumulator(title: expense.category.title)
            item.actualCents = Self.saturatedSum([item.actualCents, expense.amountCents])
            item.actualCount += 1
            grouped[expense.category.id] = item
        }

        categories = grouped.map { id, item in
            ExpenseReportCategory(
                id: id,
                title: item.title,
                expectedCents: item.expectedCents,
                actualCents: item.actualCents,
                expectedCount: item.expectedCount,
                actualCount: item.actualCount
            )
        }.sorted {
            $0.differenceCents.magnitude > $1.differenceCents.magnitude
        }
    }

    var savingsCategories: [ExpenseReportCategory] {
        categories.filter { $0.differenceCents < 0 }
            .sorted { $0.differenceCents.magnitude > $1.differenceCents.magnitude }
    }

    var overLimitCategories: [ExpenseReportCategory] {
        categories.filter { $0.differenceCents > 0 }
            .sorted { $0.differenceCents > $1.differenceCents }
    }

    var overallStatus: String {
        if differenceCents < 0 { return "saving" }
        if differenceCents > 0 { return "over_limit" }
        return "on_plan"
    }

    var partialPeriodStatusText: String? {
        guard isPartialMonth else { return nil }
        let dateRange = "\(daysElapsed) из \(daysInMonth) дней"
        if expectedTotalCents == 0 && actualTotalCents == 0 {
            return "\(periodTitle.capitalized) ещё продолжается: прошло \(dateRange). Пока недостаточно данных, чтобы оценить динамику расходов. Полной картины за месяц ещё нет."
        }
        let direction: String
        if differenceCents < 0 {
            direction = "положительная: фактические расходы ниже плана на \(MoneyFormatter.string(fromCents: differenceCents == Int64.min ? Int64.max : abs(differenceCents)))"
        } else if differenceCents > 0 {
            direction = "отрицательная: фактические расходы выше плана на \(MoneyFormatter.string(fromCents: differenceCents))"
        } else {
            direction = "нейтральная: фактические расходы соответствуют плану"
        }
        return "\(periodTitle.capitalized) ещё продолжается: прошло \(dateRange). Текущая динамика за прошедшую часть месяца — \(direction). Это предварительная оценка, полной картины за месяц пока нет."
    }

    var deterministicSummary: String {
        let actual = MoneyFormatter.string(fromCents: actualTotalCents)
        let expected = MoneyFormatter.string(fromCents: expectedTotalCents)
        let comparison: String
        if differenceCents < 0 {
            comparison = "Фактические расходы ниже плана на \(MoneyFormatter.string(fromCents: differenceCents == Int64.min ? Int64.max : abs(differenceCents))) — это экономия."
        } else if differenceCents > 0 {
            comparison = "Фактические расходы выше плана на \(MoneyFormatter.string(fromCents: differenceCents)) — лимит превышен."
        } else {
            comparison = "Фактические расходы соответствуют плану."
        }
        let base = "За \(periodTitle) ожидаемые расходы за сопоставимый период составили \(expected), фактические — \(actual). \(comparison)"
        if let partialPeriodStatusText { return base + " " + partialPeriodStatusText }
        return base
    }

    static func saturatedSum(_ values: [Int64]) -> Int64 {
        values.reduce(Int64(0)) { partial, value in
            let (sum, overflow) = partial.addingReportingOverflow(value)
            if !overflow { return sum }
            return value >= 0 ? Int64.max : Int64.min
        }
    }

    static func saturatedDifference(_ lhs: Int64, _ rhs: Int64) -> Int64 {
        let (difference, overflow) = lhs.subtractingReportingOverflow(rhs)
        if !overflow { return difference }
        return lhs >= 0 && rhs < 0 ? Int64.max : Int64.min
    }
}

struct ExpenseReportView: View {
    @Environment(\.dismiss) private var dismiss
    let expectedExpenses: [Expense]
    let actualExpenses: [Expense]
    let isPremium: Bool
    let gradientPreset: GradientPreset
    let accent: Color
    var onClose: (() -> Void)? = nil

    @State private var selectedMode: ExpenseReportMode = .statistics
    @StateObject private var qwenModel = QwenModelManager.shared
    @State private var generatedReport: FinancialReport?
    @State private var isGenerating = false
    @State private var generationError: String?
    @State private var showingModelDeleteConfirmation = false
    @State private var selectedMonth = Calendar.current.dateInterval(of: .month, for: .now)?.start ?? .now
    @State private var isReportRevealed = false
    @State private var shouldRevealWhenReady = false
    @State private var isFullscreenWaveActive = false
    @State private var fullscreenWaveScale: CGFloat = 0.01
    @State private var fullscreenWaveOpacity = 1.0
    @State private var reportButtonFrame: CGRect = .zero
    @State private var generationTask: Task<Void, Never>?
    @State private var activeGenerationID = UUID()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @EnvironmentObject private var store: AppStore

    private var animationsEnabled: Bool { store.settings.animationsEnabled }

    private var statistics: ExpenseReportStatistics {
        ExpenseReportStatistics(
            expectedExpenses: expectedExpenses,
            actualExpenses: actualExpenses,
            selectedMonth: selectedMonth
        )
    }

    private var isCurrentSelectedMonth: Bool {
        Calendar.current.isDate(selectedMonth, equalTo: .now, toGranularity: .month)
    }

    private var selectedMonthTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "LLLL yyyy"
        return formatter.string(from: selectedMonth).capitalized
    }

    private func moveSelectedMonth(by offset: Int) {
        guard let moved = Calendar.current.date(byAdding: .month, value: offset, to: selectedMonth),
              let monthStart = Calendar.current.dateInterval(of: .month, for: moved)?.start else { return }
        selectedMonth = monthStart
    }

    private var differenceColor: Color {
        if statistics.differenceCents < 0 { return .green }
        if statistics.differenceCents > 0 { return .red }
        return .secondary
    }

    private var differenceTitle: String {
        if statistics.differenceCents < 0 { return "ЭКОНОМИЯ" }
        if statistics.differenceCents > 0 { return "ПЕРЕРАСХОД" }
        return "РАЗНИЦА"
    }

    private var absoluteDifference: Int64 {
        statistics.differenceCents == Int64.min ? Int64.max : abs(statistics.differenceCents)
    }

    var body: some View {
        ZStack {
            if selectedMode == .statistics {
                reportScreen(mode: .statistics)
                    .transition(.opacity)
            } else {
                reportScreen(mode: .verbal)
                    .transition(.opacity)
            }
            if isFullscreenWaveActive { fullscreenWaveOverlay }
        }
        .coordinateSpace(name: "reportRoot")
        .onPreferenceChange(ReportButtonFramePreferenceKey.self) { reportButtonFrame = $0 }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppGradientBackground(preset: gradientPreset))
        .animation(.easeInOut(duration: 0.3), value: selectedMode)
        .sensoryFeedback(.selection, trigger: selectedMode)
        .onChange(of: selectedMonth) { _, _ in
            activeGenerationID = UUID()
            generationTask?.cancel()
            generationTask = nil
            isGenerating = false
            generatedReport = nil
            isReportRevealed = false
            shouldRevealWhenReady = false
            generationError = nil
            if case .ready = qwenModel.state { startBackgroundGeneration() }
        }
        .onChange(of: qwenModel.state) { _, state in
            if case .ready = state { startBackgroundGeneration() }
        }
        .task {
            await qwenModel.refreshAvailability()
            if case .ready = qwenModel.state { startBackgroundGeneration() }
        }
        .confirmationDialog(
            "Удалить загруженную модель Qwen?",
            isPresented: $showingModelDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("Удалить модель · освободить около 639 МБ", role: .destructive) {
                Task {
                    await qwenModel.deleteModel()
                    activeGenerationID = UUID()
                    generationTask?.cancel()
                    generationTask = nil
                    isGenerating = false
                    generatedReport = nil
                    isReportRevealed = false
                    shouldRevealWhenReady = false
                    generationError = nil
                }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Для следующего словесного отчёта модель придётся скачать заново.")
        }
    }

    private func reportScreen(mode: ExpenseReportMode) -> some View {
        ZStack {
            AppGradientBackground(preset: gradientPreset)

            VStack(spacing: 0) {
                HStack {
                    Text("Отчёт по расходам")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                    Spacer()
                    Button("Готово") {
                        if let onClose { onClose() } else { dismiss() }
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accent)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 17)

                WaveModeSelector(
                    isNeuro: Binding(
                        get: { mode == .verbal },
                        set: { selectedMode = $0 ? .verbal : .statistics }
                    ),
                    accent: accent,
                    animationsEnabled: animationsEnabled
                )
                .padding(.horizontal, 18)
                .padding(.bottom, 12)

                ScrollView(showsIndicators: false) {
                    VStack(spacing: 14) {
                        monthSelector
                        Group {
                            if mode == .statistics {
                                VStack(spacing: 14) {
                                    statisticsContent
                                    ReportAnalyticsDetails(
                                        expectedExpenses: expectedExpenses,
                                        actualExpenses: actualExpenses,
                                        selectedMonth: selectedMonth,
                                        accent: accent
                                    )
                                }
                            } else if isPremium {
                                verbalReportContent
                            } else {
                                premiumNeuroReportPlaceholder
                            }
                        }
                        .animation(.snappy(duration: 0.32), value: selectedMonth)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 7)
                    .padding(.bottom, 30)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(uiColor: .systemGroupedBackground))
    }
    private var monthSelector: some View {
        HStack(spacing: 14) {
            Button {
                moveSelectedMonth(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 34, height: 34)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(accent)
            .accessibilityLabel("Предыдущий месяц")

            Spacer(minLength: 0)
            Text(selectedMonthTitle)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .lineLimit(1)
            Spacer(minLength: 0)

            Button {
                moveSelectedMonth(by: 1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 34, height: 34)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(isCurrentSelectedMonth ? Color.secondary.opacity(0.5) : accent)
            .disabled(isCurrentSelectedMonth)
            .accessibilityLabel("Следующий месяц")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .glassBackground(in: Capsule(), tint: accent, elevated: false)
    }

    private var statisticsContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("СВОДНАЯ СТАТИСТИКА")
                .font(.system(size: 10, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(.secondary)

            HStack(spacing: 8) {
                metricCard(
                    title: statistics.isPartialMonth ? "ФАКТ ДО СЕГОДНЯ" : "РЕАЛЬНЫЕ",
                    value: MoneyFormatter.string(fromCents: statistics.actualTotalCents),
                    tint: .primary
                )
                metricCard(
                    title: statistics.isPartialMonth ? "ПЛАН ДО СЕГОДНЯ" : "ОЖИДАЕМЫЕ",
                    value: MoneyFormatter.string(fromCents: statistics.expectedTotalCents),
                    tint: .primary
                )
                metricCard(
                    title: differenceTitle,
                    value: MoneyFormatter.string(fromCents: absoluteDifference),
                    tint: differenceColor
                )
            }

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("ПО КАТЕГОРИЯМ")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.3)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Реальные − ожидаемые")
                        .font(.system(size: 9, weight: .medium))
                        .foregroundStyle(.tertiary)
                }

                if statistics.categories.isEmpty {
                    Text("Пока нет расходов для сравнения.")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 18)
                } else {
                    ForEach(Array(statistics.categories.enumerated()), id: \.element.id) { index, category in
                        if index > 0 { Divider().overlay(.primary.opacity(0.06)) }
                        categoryRow(category)
                    }
                }
            }
            .padding(15)
            .glassBackground(in: RoundedRectangle(cornerRadius: 21, style: .continuous), tint: accent)

            Text(statistics.isPartialMonth
                 ? "Учитываются записи выбранного месяца с датой по сегодня включительно. Месяц ещё не завершён."
                 : "Сравниваются записи за выбранный календарный месяц.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if !isPremium {
                Text("Вы можете получить развернутый отчет с Premium подпиской")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 14)
                    .glassBackground(in: RoundedRectangle(cornerRadius: 17, style: .continuous), tint: accent)
            } else {
                Text("Разница рассчитывается как реальные расходы минус ожидаемые. Экономия выделена зелёным, перерасход — красным.")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }


    private var premiumNeuroReportPlaceholder: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.fill")
                .font(.system(size: 25, weight: .medium))
                .foregroundStyle(accent)

            Text("Нейроотчет")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)

            Text("Эта функция доступна premium подписчикам")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 34)
        .padding(.horizontal, 18)
        .glassBackground(in: RoundedRectangle(cornerRadius: 21, style: .continuous), tint: accent)
    }

    private var verbalReportContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 9) {
                Image(systemName: "sparkles")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Развёрнутый отчёт")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Qwen3 · локальная модель")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if qwenModel.state == .ready {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(.green)
                }
            }

            if isReportRevealed, let report = generatedReport {
                generatedReportContent(report)
                reportGenerationButton(
                    title: isGenerating ? "Формирую новый отчёт…" : "Сформировать заново",
                    symbol: "arrow.clockwise",
                    showsProgress: isGenerating
                )
            } else if case .ready = qwenModel.state {
                Text("Qwen установлена. Отчёт подготавливается в фоне, пока ты находишься на этом экране.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                reportGenerationButton(
                    title: isGenerating ? "Формирую отчёт…" : "Сформировать отчёт",
                    symbol: "sparkles",
                    showsProgress: isGenerating
                )
            } else {
                modelSetupContent
            }

            Button(role: .destructive) {
                showingModelDeleteConfirmation = true
            } label: {
                Label("Удалить модель · 639 МБ", systemImage: "trash")
                    .font(.system(size: 11, weight: .medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
            }
            .disabled(isGenerating || qwenModel.state != .ready)

            if let generationError {
                Text(generationError)
                    .font(.system(size: 11))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("После загрузки модели отчёты формируются непосредственно на iPhone. Данные расходов никуда не отправляются.")
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .glassBackground(in: RoundedRectangle(cornerRadius: 21, style: .continuous), tint: accent)
    }

    @ViewBuilder
    private var modelSetupContent: some View {
        switch qwenModel.state {
        case .checking:
            HStack(spacing: 10) {
                ProgressView()
                Text("Проверяю наличие модели…")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 24)

        case .notDownloaded:
            VStack(alignment: .leading, spacing: 10) {
                Text("Модель ещё не установлена")
                    .font(.system(size: 14, weight: .semibold))
                Text("Для первого AI-отчёта нужно скачать Qwen3-0.6B Q8_0 (примерно 639 МБ). Загрузка выполняется один раз. После неё интернет для генерации не понадобится.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    qwenModel.startDownload()
                } label: {
                    Label("Скачать модель · 639 МБ", systemImage: "arrow.down.circle.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)
            }

        case .downloading(let progress):
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Скачиваю Qwen…")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Text("\(Int(progress * 100))%")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                }
                ProgressView(value: progress)
                    .tint(accent)
                Button("Отменить загрузку", role: .cancel) {
                    qwenModel.cancelDownload()
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
            }
            .padding(.vertical, 8)

        case .cancelling:
            HStack(spacing: 10) {
                ProgressView()
                Text("Отменяю загрузку…")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 24)

        case .verifying:
            HStack(spacing: 10) {
                ProgressView()
                Text("Проверяю файл модели…")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 24)

        case .ready:
            Text("Qwen установлена и готова к работе.")
                .font(.system(size: 13, weight: .medium))

        case .failed(let message):
            VStack(alignment: .leading, spacing: 10) {
                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    qwenModel.startDownload()
                } label: {
                    Label("Повторить загрузку", systemImage: "arrow.down.circle")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.bordered)
                .tint(accent)
            }
        }
    }

    @ViewBuilder
    private func generatedReportContent(_ report: FinancialReport) -> some View {
        VStack(alignment: .leading, spacing: 17) {
            reportSection(title: "ОБЩАЯ КАРТИНА", content: report.summary)

            reportListSection(
                title: "ГДЕ УДАЛОСЬ СЭКОНОМИТЬ",
                items: report.positiveChanges,
                tint: .green,
                emptyText: "В переданных данных нет категорий, где фактические расходы ниже плана."
            )

            if !statistics.overLimitCategories.isEmpty {
                reportListSection(
                    title: "ГДЕ ПРЕВЫШЕН ЛИМИТ",
                    items: report.attentionPoints,
                    tint: .red,
                    emptyText: "В переданных данных не обнаружено категорий с перерасходом."
                )
            }

            reportListSection(
                title: "ДИНАМИКА",
                items: report.trends,
                tint: accent,
                emptyText: "Для сравнения разных месяцев нужны данные за несколько отдельных периодов."
            )

            reportListSection(
                title: "КАК СОКРАТИТЬ РАСХОДЫ",
                items: report.recommendations,
                tint: .green,
                emptyText: "Нет конкретных рекомендаций, которые можно обосновать имеющимися данными."
            )

            if !report.conclusion.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                reportSection(title: "ИТОГ И ПРИОРИТЕТ", content: report.conclusion)
            }
        }
    }

    private func reportSection(title: String, content: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .tracking(1.15)
                .foregroundStyle(.secondary)
            Text(content)
                .font(.system(size: 14))
                .foregroundStyle(.primary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func reportListSection(
        title: String,
        items: [String],
        tint: Color,
        emptyText: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .center, spacing: 8) {
                Circle()
                    .fill(tint)
                    .frame(width: 9, height: 9)
                    .overlay(Circle().stroke(tint.opacity(0.25), lineWidth: 3).scaleEffect(1.45))
                Text(title)
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.05)
                    .foregroundStyle(.secondary)
            }

            if items.isEmpty {
                Text(emptyText)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 17)
            } else {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .top, spacing: 9) {
                        Circle()
                            .fill(tint)
                            .frame(width: 7, height: 7)
                            .padding(.top, 5)
                        Text(item)
                            .font(.system(size: 13))
                            .lineSpacing(2.5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.leading, 1)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func reportGenerationButton(
        title: String,
        symbol: String,
        showsProgress: Bool = false
    ) -> some View {
        Button(action: handleReportButtonTap) {
            HStack(spacing: 9) {
                if showsProgress { ProgressView().tint(.white) }
                else { Image(systemName: symbol) }
                Text(title)
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .padding(.horizontal, 18)
            .background(accent, in: Capsule())
        }
        .buttonStyle(.plain)
        .background {
            GeometryReader { proxy in
                Color.clear.preference(
                    key: ReportButtonFramePreferenceKey.self,
                    value: proxy.frame(in: .named("reportRoot"))
                )
            }
        }
    }

    @MainActor
    private func handleReportButtonTap() {
        guard case .ready = qwenModel.state else { return }
        if isGenerating {
            shouldRevealWhenReady = true
            return
        }
        if isReportRevealed {
            isReportRevealed = false
            generatedReport = nil
            shouldRevealWhenReady = true
            startBackgroundGeneration()
            return
        }
        if generatedReport != nil { revealGeneratedReport() }
        else {
            shouldRevealWhenReady = true
            startBackgroundGeneration()
        }
    }

    @MainActor
    private func startBackgroundGeneration() {
        guard isPremium, case .ready = qwenModel.state,
              !isGenerating, generatedReport == nil else { return }
        isGenerating = true
        generationError = nil
        let requestID = UUID()
        activeGenerationID = requestID
        let reportStatistics = statistics
        let modelURL = qwenModel.localModelURL

        generationTask = Task { @MainActor in
            do {
                let report = try await QwenFinancialReportGenerator.generate(
                    statistics: reportStatistics,
                    modelURL: modelURL
                )
                guard activeGenerationID == requestID else { return }
                generatedReport = report
                isGenerating = false
                generationTask = nil
                if shouldRevealWhenReady {
                    shouldRevealWhenReady = false
                    revealGeneratedReport()
                }
            } catch {
                guard activeGenerationID == requestID else { return }
                generationError = error.localizedDescription
                isGenerating = false
                generationTask = nil
                shouldRevealWhenReady = false
            }
        }
    }

    @MainActor
    private func revealGeneratedReport() {
        guard generatedReport != nil else { return }
        guard animationsEnabled && !reduceMotion else {
            isReportRevealed = true
            return
        }
        isFullscreenWaveActive = true
        fullscreenWaveScale = 0.01
        fullscreenWaveOpacity = 1
        withAnimation(.easeInOut(duration: 0.82)) { fullscreenWaveScale = 90 }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(620))
            isReportRevealed = true
            withAnimation(.easeOut(duration: 0.3)) { fullscreenWaveOpacity = 0 }
            try? await Task.sleep(for: .milliseconds(320))
            isFullscreenWaveActive = false
            fullscreenWaveOpacity = 1
            fullscreenWaveScale = 0.01
        }
    }

    private var fullscreenWaveOverlay: some View {
        GeometryReader { proxy in
            let origin = reportButtonFrame == .zero
                ? CGPoint(x: proxy.size.width / 2, y: proxy.size.height * 0.78)
                : CGPoint(x: reportButtonFrame.midX, y: reportButtonFrame.midY)
            ZStack {
                Circle()
                    .fill(AngularGradient(
                        colors: [accent, Color(hex: 0x8B6BFF), Color(hex: 0x55A7FF),
                                 Color(hex: 0x4DCB9A), Color(hex: 0xFFB547), accent],
                        center: .center
                    ))
                    .overlay { Circle().strokeBorder(Color.white.opacity(0.9), lineWidth: 2) }
                    .frame(width: 46, height: 46)
                    .scaleEffect(fullscreenWaveScale)
                    .position(origin)
                Circle()
                    .strokeBorder(Color.white.opacity(0.85), lineWidth: 2)
                    .frame(width: 62, height: 62)
                    .scaleEffect(fullscreenWaveScale * 0.88)
                    .position(origin)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .opacity(fullscreenWaveOpacity)
            .allowsHitTesting(false)
        }
        .zIndex(20)
    }

    private func metricCard(title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 8, weight: .bold))
                .tracking(0.6)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tint)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .frame(minHeight: 66)
        .glassBackground(in: RoundedRectangle(cornerRadius: 15, style: .continuous), tint: accent, elevated: false)
    }

    private func categoryRow(_ category: ExpenseReportCategory) -> some View {
        let delta = category.differenceCents
        let deltaColor: Color = delta < 0 ? .green : (delta > 0 ? .red : .secondary)
        let deltaPrefix = delta < 0 ? "−" : (delta > 0 ? "+" : "")
        let deltaMagnitude = delta == Int64.min ? Int64.max : abs(delta)

        return HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(category.title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                Text("Реальные: \(MoneyFormatter.string(fromCents: category.actualCents)) · ожидаемые: \(MoneyFormatter.string(fromCents: category.expectedCents))")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 4)
            Text(deltaPrefix + MoneyFormatter.string(fromCents: deltaMagnitude))
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(deltaColor)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.vertical, 3)
    }
}


private struct ReportAnalyticsDetails: View {
    let expectedExpenses: [Expense]
    let actualExpenses: [Expense]
    let selectedMonth: Date
    let accent: Color

    @State private var selectedForSavings: Set<UUID> = []
    @State private var selectedImportances: Set<Int> = [1]
    @State private var didInitializeSelection = false

    private var filteredExpenses: [Expense] {
        expectedExpenses.filter { selectedImportances.contains($0.importance) }
    }

    private var selectedTotal: Int64 {
        filteredExpenses.reduce(Int64(0)) { partial, expense in
            let (sum, overflow) = partial.addingReportingOverflow(
                selectedForSavings.contains(expense.id) ? expense.amountCents : 0
            )
            if !overflow { return sum }
            return expense.amountCents >= 0 ? Int64.max : Int64.min
        }
    }

    private var statistics: ExpenseReportStatistics {
        ExpenseReportStatistics(
            expectedExpenses: expectedExpenses,
            actualExpenses: actualExpenses,
            selectedMonth: selectedMonth
        )
    }

    private func total(for importance: Int) -> Int64 {
        expectedExpenses.filter { $0.importance == importance }.reduce(Int64(0)) { partial, expense in
            let (sum, overflow) = partial.addingReportingOverflow(expense.amountCents)
            if !overflow { return sum }
            return expense.amountCents >= 0 ? Int64.max : Int64.min
        }
    }

    private func count(for importance: Int) -> Int {
        expectedExpenses.filter { $0.importance == importance }.count
    }

    private func importanceTitle(_ importance: Int) -> String {
        switch importance {
        case 1: return "Необязательные"
        case 2: return "Желательные"
        default: return "Обязательные"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("АНАЛИТИКА")
                .font(.system(size: 10, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(.secondary)

            VStack(spacing: 0) {
                ForEach([3, 2, 1], id: \.self) { importance in
                    HStack(spacing: 10) {
                        Image(systemName: importance == 3 ? "checkmark.shield.fill" : (importance == 2 ? "calendar" : "minus.circle.fill"))
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(accent)
                            .frame(width: 34, height: 34)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(importanceTitle(importance))
                                .font(.system(size: 13, weight: .semibold))
                            Text("\(count(for: importance)) расходов · важность \(importance)")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(MoneyFormatter.string(fromCents: total(for: importance)))
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                    .padding(.vertical, 9)
                    if importance != 1 { Divider().overlay(.primary.opacity(0.06)) }
                }
            }
            .padding(14)
            .glassBackground(in: RoundedRectangle(cornerRadius: 19, style: .continuous), tint: accent)

            VStack(alignment: .leading, spacing: 8) {
                Text("ПОТЕНЦИАЛЬНАЯ ЭКОНОМИЯ")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.3)
                    .foregroundStyle(.secondary)
                Text(MoneyFormatter.string(fromCents: selectedTotal))
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text("Сумма выбранных расходов, от которых можно отказаться. Необязательные расходы выбраны по умолчанию.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(15)
            .glassBackground(in: RoundedRectangle(cornerRadius: 19, style: .continuous), tint: accent)

            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Выбрать расходы для экономии")
                        .font(.system(size: 13, weight: .semibold))
                    Text("Отметь необязательные или любые другие")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Menu {
                    ForEach([3, 2, 1], id: \.self) { importance in
                        Button {
                            if selectedImportances.contains(importance) {
                                selectedImportances.remove(importance)
                            } else {
                                selectedImportances.insert(importance)
                            }
                        } label: {
                            Label(importanceTitle(importance), systemImage: selectedImportances.contains(importance) ? "checkmark.square.fill" : "square")
                        }
                    }
                    Button("Все уровни важности") { selectedImportances = [1, 2, 3] }
                } label: {
                    Text("Фильтры")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(accent)
                }
            }

            if filteredExpenses.isEmpty {
                Text("Нет расходов для выбранных уровней важности.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .glassBackground(in: RoundedRectangle(cornerRadius: 16, style: .continuous), tint: accent)
            } else {
                VStack(spacing: 7) {
                    ForEach(filteredExpenses.sorted { $0.createdAt > $1.createdAt }) { expense in
                        Button {
                            if selectedForSavings.contains(expense.id) {
                                selectedForSavings.remove(expense.id)
                            } else {
                                selectedForSavings.insert(expense.id)
                            }
                        } label: {
                            HStack(spacing: 9) {
                                Image(systemName: selectedForSavings.contains(expense.id) ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundStyle(selectedForSavings.contains(expense.id) ? accent : Color.secondary)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(expense.title)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    Text("\(importanceTitle(expense.importance)) · \(expense.category.title)")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Text(MoneyFormatter.string(fromCents: expense.amountCents))
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(.primary)
                            }
                            .padding(11)
                            .glassBackground(in: RoundedRectangle(cornerRadius: 14, style: .continuous), tint: selectedForSavings.contains(expense.id) ? accent : nil, elevated: false)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 7) {
                Text("СРАВНЕНИЕ ЗА ВЫБРАННЫЙ МЕСЯЦ")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
                HStack {
                    Text("Ожидаемые")
                    Spacer()
                    Text(MoneyFormatter.string(fromCents: statistics.expectedTotalCents))
                        .fontWeight(.semibold)
                }
                HStack {
                    Text("Реальные")
                    Spacer()
                    Text(MoneyFormatter.string(fromCents: statistics.actualTotalCents))
                        .fontWeight(.semibold)
                }
                HStack {
                    Text(statistics.differenceCents > 0 ? "Превышение" : (statistics.differenceCents < 0 ? "Экономия" : "Разница"))
                    Spacer()
                    Text(MoneyFormatter.string(fromCents: statistics.differenceCents == Int64.min ? Int64.max : abs(statistics.differenceCents)))
                        .fontWeight(.bold)
                        .foregroundStyle(statistics.differenceCents > 0 ? Color.red : (statistics.differenceCents < 0 ? Color.green : Color.secondary))
                }
            }
            .font(.system(size: 12))
            .padding(14)
            .glassBackground(in: RoundedRectangle(cornerRadius: 19, style: .continuous), tint: accent)
        }
        .onAppear {
            guard !didInitializeSelection else { return }
            selectedForSavings = Set(expectedExpenses.filter { $0.importance == 1 }.map(\.id))
            didInitializeSelection = true
        }
    }
}
