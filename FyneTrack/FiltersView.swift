import SwiftUI

struct AdvancedFiltersView: View {
    @Environment(\.dismiss) private var dismiss

    @Binding var categoryFilter: ExpenseCategory?
    @Binding var importanceFilter: Int?
    @Binding var sortMode: ExpenseSort
    @Binding var nearestFirst: Bool
    @Binding var requiredOnly: Bool

    let accent: Color
    let categories: [ExpenseCategory]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Сбросить") {
                    categoryFilter = nil
                    importanceFilter = nil
                    sortMode = .added
                    nearestFirst = false
                    requiredOnly = false
                }
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.secondary)

                Spacer()
                Text("Фильтры")
                    .font(.system(size: 17, weight: .semibold, design: .rounded))
                Spacer()

                Button("Готово") { dismiss() }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(accent)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 17)

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 23) {
                    section(title: "ТИП РАСХОДА") {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            filterOption(title: "Все типы", selected: categoryFilter == nil) { categoryFilter = nil }
                            ForEach(categories) { category in
                                filterOption(title: category.title, selected: categoryFilter == category) {
                                    categoryFilter = category
                                }
                            }
                        }
                    }

                    section(title: "ВАЖНОСТЬ") {
                        LazyVGrid(columns: [
                            GridItem(.flexible(), spacing: 8),
                            GridItem(.flexible(), spacing: 8)
                        ], spacing: 8) {
                            filterOption(title: "Любая", selected: importanceFilter == nil && !requiredOnly) {
                                importanceFilter = nil
                                requiredOnly = false
                            }
                            ForEach(1...3, id: \.self) { value in
                                filterOption(title: [1: "Необязательный", 2: "Желательный", 3: "Обязательный"][value] ?? "Любая", selected: importanceFilter == value || (requiredOnly && value == 3)) {
                                    importanceFilter = value
                                    requiredOnly = false
                                }
                            }
                        }
                    }

                    section(title: "СОРТИРОВКА") {
                        VStack(spacing: 8) {
                            sortOption(title: "Сначала ближайшие", subtitle: "По дате следующей оплаты", selected: nearestFirst) {
                                nearestFirst = true
                            }
                            sortOption(title: "Сначала дорогие", subtitle: "От большей суммы к меньшей", selected: !nearestFirst && sortMode == .highestAmount) {
                                nearestFirst = false
                                sortMode = .highestAmount
                            }
                            sortOption(title: "Сначала дешёвые", subtitle: "От меньшей суммы к большей", selected: !nearestFirst && sortMode == .lowestAmount) {
                                nearestFirst = false
                                sortMode = .lowestAmount
                            }
                            sortOption(title: "По добавлению", subtitle: "Последние добавленные сверху", selected: !nearestFirst && sortMode == .added) {
                                nearestFirst = false
                                sortMode = .added
                            }
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 13)
                .padding(.bottom, 28)
            }
        }
    }

    private func section<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(.secondary)
            content()
        }
    }

    private func filterOption(title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .glassBackground(
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous),
                    tint: selected ? accent : nil
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(selected ? accent.opacity(0.68) : Color.white.opacity(0.20), lineWidth: selected ? 1.1 : 0.7)
                }
        }
        .buttonStyle(.plain)
    }

    private func sortOption(title: String, subtitle: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(selected ? accent : Color.gray)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .glassBackground(
                in: RoundedRectangle(cornerRadius: 16, style: .continuous),
                tint: selected ? accent : nil
            )
        }
        .buttonStyle(.plain)
    }
}
