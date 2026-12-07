import SwiftUI

private struct SheetRoute: Identifiable {
    enum Screen {
        case editor(Expense?, isActual: Bool)
        case settings
        case filters
        case analytics
    }

    let id = UUID()
    let screen: Screen

    init(_ screen: Screen) {
        self.screen = screen
    }
}

private struct EdgePanelRoute: Identifiable {
    enum Screen {
        case analytics
        case newExpense
    }

    let id = UUID()
    let screen: Screen
    let edge: Edge

    init(_ screen: Screen, edge: Edge) {
        self.screen = screen
        self.edge = edge
    }
}

struct ContentView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.colorScheme) private var colorScheme

    @State private var activeSheet: SheetRoute?
    @State private var edgePanel: EdgePanelRoute?
    @State private var panelDragOffset: CGFloat = 0
    @State private var categoryFilter: ExpenseCategory?
    @State private var importanceFilter: Int?
    @State private var requiredOnly = false
    @State private var nearestFirst = false
    @State private var sortMode: ExpenseSort = .added
    @State private var titleTapCount = 0
    @State private var smileRainStartDate: Date?
    @State private var showActualExpenses = false
    @Namespace private var modeSelectionAnimation

    private var sourceExpenses: [Expense] {
        showActualExpenses ? store.actualExpenses : store.expenses
    }

    private var visibleExpenses: [Expense] {
        var result = sourceExpenses

        if let categoryFilter {
            result = result.filter { $0.category == categoryFilter }
        }
        if requiredOnly {
            result = result.filter { $0.importance == 3 }
        } else if let importanceFilter {
            result = result.filter { $0.importance == importanceFilter }
        }

        if nearestFirst {
            result.sort {
                let first = $0.nextPaymentDate ?? .distantFuture
                let second = $1.nextPaymentDate ?? .distantFuture
                if first == second { return $0.createdAt > $1.createdAt }
                return first < second
            }
        } else {
            switch sortMode {
            case .added:
                result.sort { $0.createdAt > $1.createdAt }
            case .highestAmount:
                result.sort {
                    if $0.amountCents == $1.amountCents { return $0.createdAt > $1.createdAt }
                    return $0.amountCents > $1.amountCents
                }
            case .lowestAmount:
                result.sort {
                    if $0.amountCents == $1.amountCents { return $0.createdAt > $1.createdAt }
                    return $0.amountCents < $1.amountCents
                }
            }
        }
        return result
    }

    private var visibleTotal: Int64 {
        let expensesForTotal = showActualExpenses ? sourceExpenses : visibleExpenses
        return expensesForTotal.reduce(Int64(0)) { partial, expense in
            let (sum, overflow) = partial.addingReportingOverflow(expense.amountCents)
            return overflow ? Int64.max : sum
        }
    }

    private var monthTitle: String {
        Date.now.formatted(.dateTime.month(.wide).year().locale(Locale(identifier: "ru_RU")))
            .capitalized
    }

    var body: some View {
        ZStack {
            AppGradientBackground(preset: store.settings.gradientPreset)

            VStack(spacing: 17) {
                topBar
                summary
                filterBar
                expenseList
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 8)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $activeSheet) { route in
            screenContent(for: route.screen, onClose: nil)
                .environmentObject(store)
                .presentationDragIndicator(.visible)
                .presentationBackground(.clear)
        }
        .overlay {
            edgePanelOverlay
        }
        .overlay {
            if let startDate = smileRainStartDate {
                SmileRainOverlay(startDate: startDate)
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .overlay(alignment: .leading) {
            leftEdgeSwipeZone
        }
        .overlay(alignment: .trailing) {
            rightEdgeSwipeZone
        }
        .onAppear {
            updateAppIcon()
            store.refreshNotifications()
        }
        .onChange(of: colorScheme) { _, _ in updateAppIcon() }
        .onChange(of: store.settings.iconColorMode) { _, _ in updateAppIcon() }
        .onChange(of: store.settings.gradientPreset) { _, _ in updateAppIcon() }
        .onChange(of: store.settings.categories) { _, categories in
            if let categoryFilter, !categories.contains(where: { $0.id == categoryFilter.id }) {
                self.categoryFilter = nil
            }
        }
    }

    private var topBar: some View {
        VStack(spacing: 11) {
            ZStack {
                HStack(spacing: 10) {
                    Button {
                        activeSheet = SheetRoute(.settings)
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 18, weight: .semibold))
                            .frame(width: 44, height: 44)
                            .glassBackground(in: Circle(), tint: store.settings.gradientPreset.accent)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Настройки")

                    Button {
                        activeSheet = SheetRoute(.analytics)
                    } label: {
                        Image(systemName: "info.circle")
                            .font(.system(size: 18, weight: .semibold))
                            .frame(width: 44, height: 44)
                            .glassBackground(in: Circle(), tint: store.settings.gradientPreset.accent)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Отчёты")

                    Spacer(minLength: 0)

                    WaveActionButton(
                        action: {
                            activeSheet = SheetRoute(.editor(nil, isActual: showActualExpenses))
                        },
                        height: 44,
                        style: .center
                    ) {
                        Image(systemName: "plus")
                            .font(.system(size: 19, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(store.settings.gradientPreset.accent, in: Circle())
                    }
                    .frame(width: 44, height: 44)
                    .accessibilityLabel("Добавить расход")
                }

                Text("ƒyneTrack")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary.opacity(0.85))
                    .contentShape(Rectangle())
                    .onTapGesture {
                        titleTapCount += 1
                        if titleTapCount >= 7 {
                            titleTapCount = 0
                            let startDate = Date.now
                            withAnimation(.easeOut(duration: 0.22)) {
                                smileRainStartDate = startDate
                            }
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.35) {
                                withAnimation(.easeInOut(duration: 0.35)) {
                                    smileRainStartDate = nil
                                }
                            }
                        }
                    }
            }

            HStack(spacing: 5) {
                displayModeButton(title: "Ожидаемые", selected: !showActualExpenses) {
                    withAnimation(.snappy(duration: 0.24)) { showActualExpenses = false }
                }
                displayModeButton(title: "Реальные", selected: showActualExpenses) {
                    withAnimation(.snappy(duration: 0.24)) { showActualExpenses = true }
                }
            }
            .padding(4)
            .glassBackground(in: Capsule(), tint: store.settings.gradientPreset.accent)
            .frame(width: 250)
        }
    }

    private func displayModeButton(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .background {
                    if selected {
                        Capsule()
                            .fill(store.settings.gradientPreset.accent.opacity(colorScheme == .dark ? 0.30 : 0.22))
                            .overlay(Capsule().strokeBorder(store.settings.gradientPreset.accent.opacity(0.42), lineWidth: 0.8))
                            .matchedGeometryEffect(id: "display-mode-selection", in: modeSelectionAnimation)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private var summary: some View {
        VStack(spacing: 7) {
            Text(showActualExpenses ? "СОВЕРШЁННЫЕ РАСХОДЫ" : "ОЖИДАЕМЫЕ РАСХОДЫ")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .tracking(1.8)
                .foregroundStyle(.secondary)

            Text(MoneyFormatter.string(fromCents: visibleTotal))
                .font(.system(size: 39, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .minimumScaleFactor(0.65)
                .lineLimit(1)
                .foregroundStyle(.primary)

            Text(showActualExpenses ? "За всё время" : monthTitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 3)
        .padding(.bottom, 2)
        .contentShape(Rectangle())
        .simultaneousGesture(modeSwitchGesture)
        .animation(.snappy(duration: 0.25), value: visibleTotal)
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            filterButton(title: showActualExpenses ? "Необязательные" : "Ближайшие", selected: showActualExpenses ? (importanceFilter == 1) : nearestFirst) {
                if showActualExpenses {
                    requiredOnly = false
                    importanceFilter = importanceFilter == 1 ? nil : 1
                } else {
                    nearestFirst.toggle()
                }
            }
            filterButton(title: "Необходимые", selected: requiredOnly) {
                requiredOnly.toggle()
                if requiredOnly { importanceFilter = nil }
            }

            Button {
                activeSheet = SheetRoute(.filters)
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 43, height: 36)
                    .glassBackground(in: Capsule(), tint: store.settings.gradientPreset.accent)
                    .overlay(alignment: .topTrailing) {
                        if categoryFilter != nil || importanceFilter != nil || sortMode != .added {
                            Circle()
                                .fill(store.settings.gradientPreset.accent)
                                .frame(width: 7, height: 7)
                                .offset(x: -5, y: 5)
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Расширенные фильтры")
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .frame(maxWidth: .infinity)
    }

    private func filterButton(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .glassBackground(
                    in: Capsule(),
                    tint: selected ? store.settings.gradientPreset.accent : nil
                )
                .overlay {
                    Capsule().strokeBorder(
                        selected ? store.settings.gradientPreset.accent.opacity(0.68) : Color.white.opacity(colorScheme == .dark ? 0.10 : 0.36),
                        lineWidth: selected ? 1.1 : 0.7
                    )
                }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
    }

    private var expenseList: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 9) {
                if visibleExpenses.isEmpty {
                    emptyState
                        .padding(.vertical, 50)
                } else {
                    ForEach(visibleExpenses) { expense in
                        ExpenseRow(expense: expense, accent: store.settings.gradientPreset.accent, isActual: showActualExpenses)
                            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .onTapGesture {
                                activeSheet = SheetRoute(.editor(expense, isActual: showActualExpenses))
                            }
                            .contextMenu {
                                Button {
                                    activeSheet = SheetRoute(.editor(expense, isActual: showActualExpenses))
                                } label: {
                                    Label("Изменить", systemImage: "pencil")
                                }
                                Button(role: .destructive) {
                                    withAnimation(.snappy) { store.delete(expense, isActual: showActualExpenses) }
                                } label: {
                                    Label("Удалить", systemImage: "trash")
                                }
                            }
                    }
                }
            }
            .padding(11)
        }
        .glassBackground(
            in: RoundedRectangle(cornerRadius: 29, style: .continuous),
            tint: store.settings.gradientPreset.accent
        )
        .clipShape(RoundedRectangle(cornerRadius: 29, style: .continuous))
        .frame(maxHeight: .infinity)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "tray")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(.secondary)
            Text(sourceExpenses.isEmpty ? (showActualExpenses ? "Пока нет реальных расходов" : "Пока нет ожидаемых расходов") : "Ничего не найдено")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
            Text(sourceExpenses.isEmpty
                 ? (showActualExpenses ? "Добавь уже совершённую покупку или оплату кнопкой +." : "Добавь предстоящий платёж кнопкой +.")
                 : "Измени фильтры или сбрось их, чтобы увидеть расходы.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 245)
        }
        .frame(maxWidth: .infinity)
    }

    
    
    @ViewBuilder
    private func screenContent(
        for screen: SheetRoute.Screen,
        onClose: (() -> Void)?
    ) -> some View {
        ZStack {
            AppGradientBackground(preset: store.settings.gradientPreset)

            switch screen {
            case .editor(let expense, let isActual):
                ExpenseEditorView(
                    expense: expense,
                    isActual: isActual,
                    onSave: { editedExpense in
                        store.addOrUpdate(editedExpense, isActual: isActual)
                    },
                    onDelete: {
                        if let expense { store.delete(expense, isActual: isActual) }
                    },
                    onClose: onClose
                )

            case .settings:
                SettingsView(onClose: onClose)
                    .id(store.settings.theme)

            case .filters:
                AdvancedFiltersView(
                    categoryFilter: $categoryFilter,
                    importanceFilter: $importanceFilter,
                    sortMode: $sortMode,
                    nearestFirst: $nearestFirst,
                    requiredOnly: $requiredOnly,
                    accent: store.settings.gradientPreset.accent,
                    categories: store.settings.categories
                )

            case .analytics:
                ExpenseReportView(
                    expectedExpenses: store.expenses,
                    actualExpenses: store.actualExpenses,
                    isPremium: store.hasPremiumAccess,
                    gradientPreset: store.settings.gradientPreset,
                    accent: store.settings.gradientPreset.accent,
                    onClose: onClose
                )
                .presentationDetents([.large])
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var edgePanelOverlay: some View {
        
        
        ZStack {
            if let route = edgePanel {
                Color.black.opacity(colorScheme == .dark ? 0.42 : 0.22)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .onTapGesture(perform: closeEdgePanel)

                edgePanelScreenContent(for: route)
                    .offset(x: panelDragOffset)
                    .contentShape(Rectangle())
                    .simultaneousGesture(panelDismissGesture(for: route))
                    .transition(
                        .asymmetric(
                            insertion: .move(edge: route.edge).combined(with: .opacity),
                            removal: .move(edge: route.edge).combined(with: .opacity)
                        )
                    )
                    .zIndex(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .zIndex(20)
    }

    @ViewBuilder
    private func edgePanelScreenContent(for route: EdgePanelRoute) -> some View {
        switch route.screen {
        case .analytics:
            screenContent(for: .analytics, onClose: closeEdgePanel)
        case .newExpense:
            screenContent(for: .editor(nil, isActual: showActualExpenses), onClose: closeEdgePanel)
        }
    }

    private func panelDismissGesture(for route: EdgePanelRoute) -> some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .local)
            .onChanged { value in
                let horizontal = value.translation.width
                let vertical = value.translation.height
                guard abs(horizontal) > abs(vertical) * 1.15 else { return }

                switch route.edge {
                case .leading:
                    
                    panelDragOffset = min(0, horizontal)
                case .trailing:
                    
                    panelDragOffset = max(0, horizontal)
                default:
                    break
                }
            }
            .onEnded { value in
                let horizontal = value.translation.width
                let vertical = value.translation.height
                let isHorizontal = abs(horizontal) > abs(vertical) * 1.15
                let predicted = value.predictedEndTranslation.width

                let shouldClose: Bool
                switch route.edge {
                case .leading:
                    shouldClose = isHorizontal && (horizontal < -86 || predicted < -150)
                case .trailing:
                    shouldClose = isHorizontal && (horizontal > 86 || predicted > 150)
                default:
                    shouldClose = false
                }

                if shouldClose {
                    closeEdgePanel()
                } else {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
                        panelDragOffset = 0
                    }
                }
            }
    }

    private var modeSwitchGesture: some Gesture {
        DragGesture(minimumDistance: 28, coordinateSpace: .local)
            .onEnded { value in
                guard edgePanel == nil, activeSheet == nil else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > 70, abs(dx) > abs(dy) * 1.25 else { return }
                withAnimation(.snappy(duration: 0.28)) { showActualExpenses = dx < 0 }
            }
    }

    private func openEdgePanel(_ screen: EdgePanelRoute.Screen, from edge: Edge) {
        guard activeSheet == nil, edgePanel == nil else { return }
        panelDragOffset = 0
        withAnimation(.spring(response: 0.46, dampingFraction: 0.88)) {
            edgePanel = EdgePanelRoute(screen, edge: edge)
        }
    }

    private func closeEdgePanel() {
        
        
        withAnimation(.spring(response: 0.44, dampingFraction: 0.88)) {
            edgePanel = nil
        }
    }

    private var leftEdgeSwipeZone: some View {
        Group {
            if edgePanel == nil && activeSheet == nil {
                Color.clear
                    .frame(width: 28)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 18, coordinateSpace: .local)
                            .onEnded { value in
                                let horizontal = value.translation.width
                                let vertical = value.translation.height
                                guard horizontal > 64, horizontal > abs(vertical) * 1.25 else { return }
                                openEdgePanel(.analytics, from: .leading)
                            }
                    )
                    .accessibilityHidden(true)
            }
        }
    }

    private var rightEdgeSwipeZone: some View {
        Group {
            if edgePanel == nil && activeSheet == nil {
                Color.clear
                    .frame(width: 28)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 18, coordinateSpace: .local)
                            .onEnded { value in
                                let horizontal = value.translation.width
                                let vertical = value.translation.height
                                guard horizontal < -64, abs(horizontal) > abs(vertical) * 1.25 else { return }
                                openEdgePanel(.newExpense, from: .trailing)
                            }
                    )
                    .accessibilityHidden(true)
            }
        }
    }

    private func updateAppIcon() {
        IconManager.apply(
            mode: store.settings.iconColorMode,
            gradient: store.settings.gradientPreset,
            colorScheme: colorScheme
        )
    }
}

private struct ExpenseRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let expense: Expense
    let accent: Color
    let isActual: Bool

    private var dueDescription: String {
        guard let date = expense.nextPaymentDate else { return "Дата не указана" }
        if isActual { return "Расход от \(date.shortRussian)" }
        if Calendar.current.isDateInToday(date) { return "Оплата сегодня" }
        if Calendar.current.isDateInTomorrow(date) { return "Оплата завтра" }
        return "Оплата \(date.shortRussian)"
    }

    private var dueColor: Color {
        if isActual { return .secondary }
        guard let date = expense.nextPaymentDate,
              Calendar.current.startOfDay(for: date) < Calendar.current.startOfDay(for: .now) else {
            return .secondary
        }
        return .red
    }

    private var importanceTitle: String {
        switch expense.importance {
        case 1: return "Необязательный"
        case 2: return "Желательный"
        default: return "Обязательный"
        }
    }

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: expense.category.symbol)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(accent)
                .frame(width: 44, height: 44)
                .background(accent.opacity(colorScheme == .dark ? 0.18 : 0.13), in: RoundedRectangle(cornerRadius: 15, style: .continuous))

            VStack(alignment: .leading, spacing: 5) {
                Text(expense.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(colorScheme == .dark ? Color.white : Color.black)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Text(expense.category.title)
                    Text("·")
                    Text(importanceTitle)
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(colorScheme == .dark ? Color.white.opacity(0.72) : Color.black.opacity(0.68))
                Text(dueDescription)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(dueColor)
                    .lineLimit(1)
                if isActual {
                    HStack(spacing: 4) {
                        Image(systemName: expense.source == .automatic ? "arrow.down.circle" : "pencil.circle")
                            .font(.system(size: 10, weight: .medium))
                        Text(expense.source.label)
                            .font(.system(size: 10, weight: .medium))
                    }
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            Text(MoneyFormatter.string(fromCents: expense.amountCents))
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(colorScheme == .dark ? Color.white : Color.black)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 13)
        .glassBackground(
            in: RoundedRectangle(cornerRadius: 21, style: .continuous),
            tint: accent
        )
    }
}


private struct SmileRainOverlay: View {
    let startDate: Date

    private let particleCount = 44

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
            let elapsed = max(0, timeline.date.timeIntervalSince(startDate))

            Canvas { context, size in
                guard size.width > 0, size.height > 0 else { return }

                for index in 0..<particleCount {
                    let seed = Double(index)
                    let delay = random(seed, salt: 1) * 0.34
                    let duration = 1.45 + random(seed, salt: 2) * 0.50
                    let progress = (elapsed - delay) / duration

                    guard (0...1).contains(progress) else { continue }

                    
                    let fall = progress * 0.62 + progress * progress * 0.38
                    let lane = (seed + 0.5) / Double(particleCount)
                    let jitter = (random(seed, salt: 3) - 0.5) * size.width / Double(particleCount) * 1.8
                    let baseX = min(max(lane * size.width + jitter, 12), size.width - 12)
                    let swayPhase = random(seed, salt: 4) * .pi * 2
                    let sway = sin(progress * .pi * 2.2 + swayPhase) * 13
                    let drift = (random(seed, salt: 5) - 0.5) * 30 * progress
                    let x = min(max(baseX + sway + drift, 10), size.width - 10)
                    let y = -38 + fall * (size.height + 76)

                    let fadeIn = min(progress / 0.12, 1)
                    let fadeOut = min((1 - progress) / 0.17, 1)
                    let opacity = max(0, min(fadeIn, fadeOut)) * 0.94
                    let fontSize = 13 + random(seed, salt: 6) * 7
                    let rotation = (random(seed, salt: 7) - 0.5) * 18

                    let smile = Text(":)")
                        .font(.system(size: fontSize, weight: .bold, design: .rounded))
                        .foregroundColor(.white.opacity(opacity))

                    var particleContext = context
                    particleContext.translateBy(x: x, y: y)
                    particleContext.rotate(by: .degrees(rotation))
                    particleContext.draw(smile, at: .zero)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func random(_ seed: Double, salt: Double) -> Double {
        let value = sin(seed * 127.1 + salt * 311.7) * 43_758.5453
        return value - floor(value)
    }
}
