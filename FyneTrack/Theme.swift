import SwiftUI
import UIKit

extension GradientPreset {
    func colors(for colorScheme: ColorScheme) -> [Color] {
        let isDark = colorScheme == .dark
        switch self {
        case .orange:
            return isDark
                ? [Color(hex: 0x783B1D), Color(hex: 0x3D2A2A), Color(hex: 0x20212A)]
                : [Color(hex: 0xFFD0A8), Color(hex: 0xFFE1C9), Color(hex: 0xF5E8E2)]
        case .blue:
            return isDark
                ? [Color(hex: 0x244E75), Color(hex: 0x27384F), Color(hex: 0x20212A)]
                : [Color(hex: 0xB9DFFF), Color(hex: 0xD9E9FF), Color(hex: 0xEEF0F8)]
        case .purple:
            return isDark
                ? [Color(hex: 0x563A79), Color(hex: 0x3B304F), Color(hex: 0x20212A)]
                : [Color(hex: 0xDCC8FF), Color(hex: 0xEADFFF), Color(hex: 0xF2EAF7)]
        case .green:
            return isDark
                ? [Color(hex: 0x285E4A), Color(hex: 0x2C403C), Color(hex: 0x20212A)]
                : [Color(hex: 0xBDEAD0), Color(hex: 0xD9F0E0), Color(hex: 0xEDF1E8)]
        case .pink:
            return isDark
                ? [Color(hex: 0x713F60), Color(hex: 0x463448), Color(hex: 0x20212A)]
                : [Color(hex: 0xFFC9DA), Color(hex: 0xF7DCE8), Color(hex: 0xF4EAF0)]
        case .cyan:
            return isDark
                ? [Color(hex: 0x245E68), Color(hex: 0x2A414A), Color(hex: 0x20212A)]
                : [Color(hex: 0xB8EAF0), Color(hex: 0xD8F0F1), Color(hex: 0xEAF0F2)]
        case .solid:
            return [isDark ? Color.black : Color.white]
        }
    }

    var accent: Color {
        switch self {
        case .orange: return Color(hex: 0xE98745)
        case .blue: return Color(hex: 0x5799D5)
        case .purple: return Color(hex: 0x9974D3)
        case .green: return Color(hex: 0x58A982)
        case .pink: return Color(hex: 0xD979A0)
        case .cyan: return Color(hex: 0x4EAFB9)
        case .solid: return Color(hex: 0x707070)
        }
    }
}

extension Color {
    init(hex: UInt, alpha: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: alpha
        )
    }
}

struct AppGradientBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    let preset: GradientPreset

    var body: some View {
        Color(uiColor: .systemGroupedBackground)
            .overlay {
                if preset != .solid {
                    RadialGradient(
                        colors: [preset.accent.opacity(colorScheme == .dark ? 0.10 : 0.075), .clear],
                        center: .topTrailing,
                        startRadius: 8,
                        endRadius: 430
                    )
                }
            }
            .ignoresSafeArea()
    }
}

enum MoneyFormatter {
    static func string(fromCents cents: Int64, currencyCode: String? = nil) -> String {
        let code = currencyCode ?? UserDefaults.standard.string(forKey: "FyneTrack.currencyCode") ?? "RUB"
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        formatter.maximumFractionDigits = 2
        formatter.minimumFractionDigits = cents % 100 == 0 ? 0 : 2
        let amount = Double(cents) / 100
        return formatter.string(from: NSNumber(value: amount)) ?? "\\(amount) \\(code)"
    }

    static func cents(from text: String) -> Int64? {
        let cleaned = text
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")
        guard let decimal = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")), decimal > 0 else {
            return nil
        }
        var multiplied = decimal * 100
        var rounded = Decimal()
        NSDecimalRound(&rounded, &multiplied, 0, .plain)
        let number = NSDecimalNumber(decimal: rounded)
        guard number != .notANumber, number.compare(NSDecimalNumber(value: Int64.max)) != .orderedDescending else {
            return nil
        }
        let result = number.int64Value
        return result > 0 ? result : nil
    }
}

extension Date {
    var shortRussian: String {
        formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "ru_RU")))
    }
}




private struct GlassSurfaceModifier<S: InsettableShape>: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme

    let shape: S
    let tint: Color?
    let elevated: Bool

    func body(content: Content) -> some View {
        content.background {
            shape
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
                .overlay {
                    if let tint {
                        shape.fill(tint.opacity(colorScheme == .dark ? 0.10 : 0.055))
                    }
                }
                .overlay {
                    shape.strokeBorder(
                        Color(uiColor: .separator).opacity(colorScheme == .dark ? 0.45 : 0.28),
                        lineWidth: 0.7
                    )
                }
                .shadow(
                    color: Color.black.opacity(elevated ? (colorScheme == .dark ? 0.12 : 0.035) : 0),
                    radius: elevated ? 12 : 0,
                    x: 0,
                    y: elevated ? 4 : 0
                )
        }
    }
}

extension View {
    func glassBackground<S: InsettableShape>(
        in shape: S,
        tint: Color? = nil,
        elevated: Bool = true
    ) -> some View {
        modifier(GlassSurfaceModifier(shape: shape, tint: tint, elevated: elevated))
    }
}
