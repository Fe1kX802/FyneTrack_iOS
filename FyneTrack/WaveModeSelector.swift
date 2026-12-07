import SwiftUI
import UIKit

struct WaveModeSelector: View {
    @Binding var isNeuro: Bool
    let accent: Color
    let animationsEnabled: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var gradientRotation = 0.0

    var body: some View {
        HStack(spacing: 5) {
            modeButton(title: "Статистика", selected: !isNeuro) {
                isNeuro = false
            }

            modeButton(title: "Нейроотчёт", selected: isNeuro, symbol: "sparkles") {
                isNeuro = true
            }
        }
        .padding(4)
        .background {
            Capsule().fill(Color(uiColor: .secondarySystemGroupedBackground))
        }
        .overlay {
            Capsule().strokeBorder(Color(uiColor: .separator).opacity(0.35), lineWidth: 0.7)
        }
        .frame(height: 54)
        .onAppear(perform: startGradientAnimation)
        .onChange(of: reduceMotion) { _, _ in
            startGradientAnimation()
        }
        .onChange(of: animationsEnabled) { _, _ in
            startGradientAnimation()
        }
        .accessibilityElement(children: .contain)
    }

    private func startGradientAnimation() {
        guard animationsEnabled && !reduceMotion else {
            gradientRotation = 0
            return
        }
        withAnimation(.linear(duration: 5).repeatForever(autoreverses: false)) {
            gradientRotation = 360
        }
    }

    private func modeButton(
        title: String,
        selected: Bool,
        symbol: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 12, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? Color.primary : Color.secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background {
                if selected {
                    Capsule().fill(accent.opacity(colorScheme == .dark ? 0.16 : 0.10))
                }
            }
            .overlay {
                if title == "Нейроотчёт" {
                    Capsule()
                        .strokeBorder(
                            AngularGradient(
                                colors: [
                                    Color(hex: 0xFF5B63),
                                    Color(hex: 0xFFB547),
                                    Color(hex: 0xF5DF5B),
                                    Color(hex: 0x4DCB9A),
                                    Color(hex: 0x55A7FF),
                                    Color(hex: 0xA77BFF),
                                    Color(hex: 0xFF5B63)
                                ],
                                center: .center,
                                startAngle: .degrees(gradientRotation),
                                endAngle: .degrees(gradientRotation + 360)
                            ),
                            lineWidth: selected ? 2.4 : 1.7
                        )
                        .opacity(selected ? 1 : 0.9)
                        .shadow(color: Color(hex: 0x8B6BFF).opacity(0.35), radius: selected ? 7 : 3)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct WaveActionButton<Label: View>: View {
    let action: () -> Void
    let height: CGFloat
    let isDisabled: Bool
    let animationsEnabled: Bool
    @ViewBuilder let label: () -> Label

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isAnimating = false
    @State private var feedbackProgress = 0.0

    init(
        action: @escaping () -> Void,
        height: CGFloat = 58,
        isDisabled: Bool = false,
        animationsEnabled: Bool = true,
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.action = action
        self.height = height
        self.isDisabled = isDisabled
        self.animationsEnabled = animationsEnabled
        self.label = label
    }

    var body: some View {
        Button {
            guard !isDisabled, !isAnimating else { return }
            guard animationsEnabled && !reduceMotion else {
                action()
                return
            }
            isAnimating = true
            feedbackProgress = 0
            withAnimation(.easeOut(duration: 0.42)) { feedbackProgress = 1 }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(220))
                action()
                try? await Task.sleep(for: .milliseconds(260))
                isAnimating = false
                feedbackProgress = 0
            }
        } label: {
            ZStack {
                label()
                if isAnimating {
                    Capsule()
                        .fill(RadialGradient(
                            colors: [Color.white.opacity(0.52), Color(hex: 0xA78BFA).opacity(0.28), .clear],
                            center: .center, startRadius: 2, endRadius: 150
                        ))
                        .opacity(1 - feedbackProgress)
                        .allowsHitTesting(false)
                    Capsule()
                        .strokeBorder(AngularGradient(
                            colors: [Color.white, Color(hex: 0xFFCB75), Color(hex: 0xFF6D9A),
                                     Color(hex: 0x8A7BFF), Color(hex: 0x69D8FF), Color.white],
                            center: .center,
                            startAngle: .degrees(feedbackProgress * 180),
                            endAngle: .degrees(feedbackProgress * 180 + 360)
                        ), lineWidth: 3)
                        .opacity(1 - feedbackProgress)
                        .shadow(color: Color(hex: 0x9B7BFF).opacity(0.7 * (1 - feedbackProgress)), radius: 12)
                        .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .clipShape(Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .contentShape(Capsule())
        .disabled(isDisabled)
    }
}
