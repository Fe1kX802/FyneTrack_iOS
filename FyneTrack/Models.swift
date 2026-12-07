import Foundation
import SwiftUI

struct ExpenseCategory: Codable, Identifiable, Hashable {
    let id: String
    var title: String
    var symbol: String

    init(id: String, title: String, symbol: String = "tag") {
        self.id = id
        self.title = title
        self.symbol = symbol
    }

    static let subscription = ExpenseCategory(id: "subscription", title: "Подписки", symbol: "repeat")
    static let other = ExpenseCategory(id: "other", title: "Прочее", symbol: "square.grid.2x2")
    static let groceries = ExpenseCategory(id: "groceries", title: "Продукты", symbol: "basket")
    static let car = ExpenseCategory(id: "car", title: "Автомобиль", symbol: "car.side")

    static let defaultCategories: [ExpenseCategory] = [.subscription, .other]
    static var allCases: [ExpenseCategory] { defaultCategories }

    private enum CodingKeys: String, CodingKey { case id, title, symbol }

    init(from decoder: Decoder) throws {
        if let singleValue = try? decoder.singleValueContainer(),
           let rawValue = try? singleValue.decode(String.self) {
            switch rawValue {
            case "subscription": self = .subscription
            case "groceries": self = .groceries
            case "car": self = .car
            case "other": self = .other
            default: self.init(id: rawValue, title: rawValue, symbol: "tag")
            }
            return
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedID = try container.decode(String.self, forKey: .id)
        let decodedTitle = try container.decode(String.self, forKey: .title)
        let decodedSymbol = try container.decodeIfPresent(String.self, forKey: .symbol) ?? "tag"
        self.init(id: decodedID, title: decodedTitle, symbol: decodedSymbol)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(symbol, forKey: .symbol)
    }
}

enum AppTheme: String, CaseIterable, Codable, Identifiable {
    case automatic
    case light
    case dark

    var id: String { rawValue }
    var title: String {
        switch self {
        case .automatic: return "Автоматически"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .automatic: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum GradientPreset: String, CaseIterable, Codable, Identifiable {
    case orange
    case blue
    case purple
    case green
    case pink
    case cyan
    case solid

    var id: String { rawValue }

    var title: String {
        switch self {
        case .orange: return "Оранжевый"
        case .blue: return "Голубой"
        case .purple: return "Фиолетовый"
        case .green: return "Зелёный"
        case .pink: return "Розовый"
        case .cyan: return "Бирюзовый"
        case .solid: return "Однотонный"
        }
    }

    var iconName: String {
        self == .solid ? "AppIconOrange" : "AppIcon" + rawValue.capitalized
    }
}

enum IconColorMode: String, CaseIterable, Codable, Identifiable {
    case automatic
    case light
    case dark
    case gradient

    var id: String { rawValue }
    var title: String {
        switch self {
        case .automatic: return "Автоматически"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        case .gradient: return "В тон градиента"
        }
    }
}

enum NotificationPriority: String, CaseIterable, Codable, Identifiable {
    case all
    case mediumAndHigh
    case highOnly

    var id: String { rawValue }
    var title: String {
        switch self {
        case .all: return "Важность 1, 2 и 3"
        case .mediumAndHigh: return "Важность 2 и 3"
        case .highOnly: return "Только важность 3"
        }
    }

    func includes(_ importance: Int) -> Bool {
        switch self {
        case .all: return (1...3).contains(importance)
        case .mediumAndHigh: return importance >= 2
        case .highOnly: return importance == 3
        }
    }
}

enum ExpenseSort: String, CaseIterable, Identifiable {
    case added
    case highestAmount
    case lowestAmount

    var id: String { rawValue }
    var title: String {
        switch self {
        case .added: return "По добавлению"
        case .highestAmount: return "Сначала дорогие"
        case .lowestAmount: return "Сначала дешёвые"
        }
    }
}

enum ExpenseEntrySource: String, Codable {
    case manual
    case automatic

    var label: String {
        switch self {
        case .manual: return "Добавлено вручную"
        case .automatic: return "Добавлено автоматически"
        }
    }
}

struct Expense: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var amountCents: Int64
    var nextPaymentDate: Date?
    var importance: Int
    var category: ExpenseCategory
    var createdAt: Date
    var source: ExpenseEntrySource
    
    var bankTransactionID: String?

    private enum CodingKeys: String, CodingKey {
        case id, title, amountCents, nextPaymentDate, importance, category, createdAt, source, bankTransactionID
    }

    init(
        id: UUID = UUID(),
        title: String,
        amountCents: Int64,
        nextPaymentDate: Date? = nil,
        importance: Int = 2,
        category: ExpenseCategory = .other,
        createdAt: Date = .now,
        source: ExpenseEntrySource = .manual,
        bankTransactionID: String? = nil
    ) {
        self.id = id
        self.title = title
        self.amountCents = amountCents
        self.nextPaymentDate = nextPaymentDate
        self.importance = min(max(importance, 1), 3)
        self.category = category
        self.createdAt = createdAt
        self.source = source
        self.bankTransactionID = bankTransactionID
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        amountCents = try container.decode(Int64.self, forKey: .amountCents)
        nextPaymentDate = try container.decodeIfPresent(Date.self, forKey: .nextPaymentDate)
        importance = min(max(try container.decodeIfPresent(Int.self, forKey: .importance) ?? 2, 1), 3)
        category = try container.decodeIfPresent(ExpenseCategory.self, forKey: .category) ?? .other
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? .now
        source = try container.decodeIfPresent(ExpenseEntrySource.self, forKey: .source) ?? .manual
        bankTransactionID = try container.decodeIfPresent(String.self, forKey: .bankTransactionID)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(amountCents, forKey: .amountCents)
        try container.encodeIfPresent(nextPaymentDate, forKey: .nextPaymentDate)
        try container.encode(importance, forKey: .importance)
        try container.encode(category, forKey: .category)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(source, forKey: .source)
        try container.encodeIfPresent(bankTransactionID, forKey: .bankTransactionID)
    }
}


enum AppCurrency: String, CaseIterable, Codable, Identifiable {
    case RUB, USD, EUR, GBP, KZT, BYN, TRY, CNY, AED, CHF, CAD, AUD, PLN, UAH

    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .RUB: return "₽"
        case .USD: return "$"
        case .EUR: return "€"
        case .GBP: return "£"
        case .KZT: return "₸"
        case .BYN: return "Br"
        case .TRY: return "₺"
        case .CNY: return "¥"
        case .AED: return "د.إ"
        case .CHF: return "CHF"
        case .CAD: return "CA$"
        case .AUD: return "A$"
        case .PLN: return "zł"
        case .UAH: return "₴"
        }
    }
    var title: String {
        switch self {
        case .RUB: return "Российский рубль (₽)"
        case .USD: return "Доллар США ($)"
        case .EUR: return "Евро (€)"
        case .GBP: return "Фунт стерлингов (£)"
        case .KZT: return "Казахстанский тенге (₸)"
        case .BYN: return "Белорусский рубль (Br)"
        case .TRY: return "Турецкая лира (₺)"
        case .CNY: return "Китайский юань (¥)"
        case .AED: return "Дирхам ОАЭ (د.إ)"
        case .CHF: return "Швейцарский франк (CHF)"
        case .CAD: return "Канадский доллар (CA$)"
        case .AUD: return "Австралийский доллар (A$)"
        case .PLN: return "Польский злотый (zł)"
        case .UAH: return "Украинская гривна (₴)"
        }
    }
}

struct AppSettings: Codable, Equatable {
    var gradientPreset: GradientPreset = .orange
    var iconColorMode: IconColorMode = .automatic
    var notificationsEnabled = false
    var notificationDays = 3
    var notificationPriority: NotificationPriority = .all
    var theme: AppTheme = .automatic
    var currency: AppCurrency = .RUB
    
    var debugPremiumEnabled = false
    var bankConnectionEnabled = false
    var developerModeEnabled = false
    var animationsEnabled = true
    var categories: [ExpenseCategory] = ExpenseCategory.defaultCategories

    private enum CodingKeys: String, CodingKey {
        case gradientPreset
        case iconColorMode
        case notificationsEnabled
        case notificationDays
        case notificationPriority
        case theme
        case currency
        case debugPremiumEnabled
        case bankConnectionEnabled
        case developerModeEnabled
        case animationsEnabled
        case categories
    }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        gradientPreset = try container.decodeIfPresent(GradientPreset.self, forKey: .gradientPreset) ?? .orange
        iconColorMode = try container.decodeIfPresent(IconColorMode.self, forKey: .iconColorMode) ?? .automatic
        notificationsEnabled = try container.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? false
        notificationDays = try container.decodeIfPresent(Int.self, forKey: .notificationDays) ?? 3
        notificationPriority = try container.decodeIfPresent(NotificationPriority.self, forKey: .notificationPriority) ?? .all
        theme = try container.decodeIfPresent(AppTheme.self, forKey: .theme) ?? .automatic
        currency = try container.decodeIfPresent(AppCurrency.self, forKey: .currency) ?? .RUB
        debugPremiumEnabled = try container.decodeIfPresent(Bool.self, forKey: .debugPremiumEnabled) ?? false
        bankConnectionEnabled = try container.decodeIfPresent(Bool.self, forKey: .bankConnectionEnabled) ?? false
        developerModeEnabled = try container.decodeIfPresent(Bool.self, forKey: .developerModeEnabled) ?? false
        animationsEnabled = try container.decodeIfPresent(Bool.self, forKey: .animationsEnabled) ?? true
        categories = try container.decodeIfPresent([ExpenseCategory].self, forKey: .categories) ?? ExpenseCategory.defaultCategories
        if categories.isEmpty { categories = ExpenseCategory.defaultCategories }
    }
}




enum PremiumAccessPolicy {
    static func hasAccess(verifiedEntitlement: Bool, debugOverride: Bool) -> Bool {
        if verifiedEntitlement { return true }
        #if DEBUG
        return debugOverride
        #else
        return false
        #endif
    }
}
