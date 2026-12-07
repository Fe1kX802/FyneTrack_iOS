import SwiftUI
import UIKit
import DistortionWavesKit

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
    @State private var hasTriggeredAction = false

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

    private var actionWaveStyle: DistortionWaveStyle {
        var style = DistortionWaveStyle.center
        style.palette = .colorful
        style.anticipation = 0.08
        style.travel = 0.46
        style.linger = 0
        style.rimFade = 0.42
        style.hairlineLinger = 0.02
        style.hairlineFade = 0.44
        style.particleLife = 0.45
        style.particleCount = 28
        style.amplitude = 10
        style.blur = 5
        style.aberration = 0.25
        style.rimWidth = 8
        style.cornerRadius = height / 2
        return style
    }

    var body: some View {
        Button {
            guard !isDisabled, !isAnimating else { return }
            guard animationsEnabled && !reduceMotion else {
                action()
                return
            }
            hasTriggeredAction = false
            isAnimating = true
        } label: {
            GeometryReader { proxy in
                DistortionWave(
                    isRevealed: isAnimating,
                    source: CGRect(
                        x: proxy.size.width / 2 - 18,
                        y: proxy.size.height / 2 - 18,
                        width: 36,
                        height: 36
                    ),
                    style: actionWaveStyle,
                    onFinish: {
                        guard isAnimating, !hasTriggeredAction else { return }
                        hasTriggeredAction = true
                        action()
                    }
                ) {
                    label()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } revealed: {
                    label()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipShape(Capsule())
            }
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
