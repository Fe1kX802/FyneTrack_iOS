import SwiftUI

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
        Group {
            if preset == .solid {
                preset.colors(for: colorScheme)[0]
            } else {
                LinearGradient(colors: preset.colors(for: colorScheme), startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
        .overlay(alignment: .topTrailing) {
            if preset != .solid {
            Circle()
                .fill(preset.accent.opacity(colorScheme == .dark ? 0.15 : 0.20))
                .frame(width: 260, height: 260)
                .blur(radius: 75)
                .offset(x: 110, y: -105)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if preset != .solid {
            Circle()
                .fill(preset.accent.opacity(colorScheme == .dark ? 0.12 : 0.16))
                .frame(width: 240, height: 240)
                .blur(radius: 85)
                .offset(x: -100, y: 100)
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

    private var isDark: Bool { colorScheme == .dark }

    func body(content: Content) -> some View {
        content.background {
            shape
                .fill(.regularMaterial)
                .overlay {
                    shape.fill(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(isDark ? 0.12 : 0.52), location: 0),
                                .init(color: Color.white.opacity(isDark ? 0.045 : 0.20), location: 0.34),
                                .init(color: Color.clear, location: 0.68),
                                .init(color: Color.black.opacity(isDark ? 0.12 : 0.035), location: 1)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                }
                .overlay {
                    if let tint {
                        shape.fill(tint.opacity(isDark ? 0.075 : 0.045))
                    }
                }
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(isDark ? 0.28 : 0.78),
                                Color.white.opacity(isDark ? 0.10 : 0.34),
                                Color.white.opacity(isDark ? 0.06 : 0.18)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
                }
                .shadow(
                    color: elevated ? Color.black.opacity(isDark ? 0.16 : 0.075) : .clear,
                    radius: elevated ? 18 : 0,
                    x: 0,
                    y: elevated ? 7 : 0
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
