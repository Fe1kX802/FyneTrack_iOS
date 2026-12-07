import SwiftUI
import UIKit
import DistortionWavesKit

struct WaveModeSelector: View {
    @Binding var isNeuro: Bool
    let accent: Color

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
            Capsule()
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
        }
        .overlay {
            Capsule()
                .strokeBorder(Color(uiColor: .separator).opacity(0.35), lineWidth: 0.7)
        }
        .frame(height: 54)
        .onAppear(perform: startGradientAnimation)
        .onChange(of: reduceMotion) { _, reduced in
            if reduced {
                gradientRotation = 0
            } else {
                startGradientAnimation()
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func startGradientAnimation() {
        guard !reduceMotion else { return }
        withAnimation(.linear(duration: 7).repeatForever(autoreverses: false)) {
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
                    Capsule()
                        .fill(accent.opacity(colorScheme == .dark ? 0.16 : 0.10))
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
                            lineWidth: selected ? 2 : 1.5
                        )
                        .opacity(selected ? 1 : 0.82)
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
    let style: DistortionWaveStyle
    let isDisabled: Bool
    @ViewBuilder let label: () -> Label

    @State private var isRevealed = false

    init(
        action: @escaping () -> Void,
        height: CGFloat = 52,
        style: DistortionWaveStyle = .center,
        isDisabled: Bool = false,
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.action = action
        self.height = height
        self.style = style
        self.isDisabled = isDisabled
        self.label = label
    }

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            let sourceWidth = min(44, size.width * 0.82)
            let sourceHeight = min(44, size.height * 0.82)
            DistortionWave(
                isRevealed: isRevealed,
                source: CGRect(
                    x: (size.width - sourceWidth) / 2,
                    y: (size.height - sourceHeight) / 2,
                    width: sourceWidth,
                    height: sourceHeight
                ),
                style: waveStyle,
                onFinish: finishWave
            ) {
                actionButton
            } revealed: {
                actionButton
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .contain)
    }

    private var waveStyle: DistortionWaveStyle {
        var tuned = style
        tuned.palette = .colorful
        tuned.anticipation = 0.07
        tuned.travel = 0.85
        tuned.particleCount = 12
        tuned.particleLife = 0.85
        tuned.particleSpread = 0.55
        tuned.aberration = 0.08
        tuned.amplitude = 6
        tuned.blur = 2.5
        tuned.strength = 0.38
        tuned.rimStrength = 0.42
        tuned.rimWidth = 4
        tuned.rimPulse = 0.18
        tuned.cornerRadius = height / 2
        return tuned
    }

    private var actionButton: some View {
        Button {
            guard !isRevealed, !isDisabled else { return }
            isRevealed = true
        } label: {
            label()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled || isRevealed)
    }

    private func finishWave() {
        guard isRevealed else { return }
        isRevealed = false
        action()
    }
}
