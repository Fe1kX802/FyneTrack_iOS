import SwiftUI
import DistortionWavesKit

struct WaveModeSelector: View {
    @Binding var isNeuro: Bool
    let accent: Color

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isRevealed = false
    @State private var isTransitioning = false
    @State private var settledMode = false
    @State private var outgoingMode = false
    @State private var incomingMode = false
    @State private var gradientRotation = 0.0

    private var waveStyle: DistortionWaveStyle {
        var style = DistortionWaveStyle.center
        style.palette = .colorful
        style.anticipation = 0.16
        style.travel = 1.65
        style.linger = -0.12
        style.rimFade = 1.25
        style.hairlineLinger = 0.18
        style.hairlineFade = 1.35
        style.cornerRadius = 28
        style.rimWidth = 9
        style.rimPulse = 0.48
        style.particleCount = 42
        style.particleLife = 1.3
        style.particleSpread = 0.82
        style.aberration = 0.32
        style.amplitude = 15
        style.blur = 9
        style.strength = 0.78
        style.rimStrength = 0.72
        return style
    }

    var body: some View {
        GeometryReader { geometry in
            DistortionWave(
                isRevealed: isRevealed,
                source: CGRect(
                    x: geometry.size.width / 2 - 22,
                    y: geometry.size.height / 2 - 22,
                    width: 44,
                    height: 44
                ),
                style: waveStyle,
                onFinish: finishTransition
            ) {
                selector(mode: outgoingMode)
            } revealed: {
                selector(mode: incomingMode)
            }
        }
        .frame(height: 58)
        .frame(maxWidth: .infinity)
        .onAppear {
            settledMode = isNeuro
            outgoingMode = isNeuro
            incomingMode = isNeuro
            if !reduceMotion {
                startGradientAnimation()
            }
        }
        .onChange(of: reduceMotion) { _, isReduced in
            if isReduced {
                gradientRotation = 0
            } else {
                startGradientAnimation()
            }
        }
        .onChange(of: isNeuro) { _, newValue in
            if !isTransitioning {
                settledMode = newValue
                outgoingMode = newValue
                incomingMode = newValue
            }
        }
    }

    private func startGradientAnimation() {
        withAnimation(.linear(duration: 5).repeatForever(autoreverses: false)) {
            gradientRotation = 360
        }
    }

    private func select(_ mode: Bool) {
        guard !isTransitioning, mode != settledMode else { return }

        if isRevealed {
            outgoingMode = mode
            incomingMode = settledMode
        } else {
            outgoingMode = settledMode
            incomingMode = mode
        }

        isTransitioning = true
        isRevealed.toggle()
    }

    private func finishTransition() {
        let destination = isRevealed ? incomingMode : outgoingMode
        settledMode = destination
        isNeuro = destination
        isTransitioning = false
    }

    private func selector(mode: Bool) -> some View {
        HStack(spacing: 5) {
            modeButton(title: "Статистика", selected: !mode) {
                select(false)
            }

            modeButton(title: "Нейроотчёт", selected: mode, symbol: "sparkles") {
                select(true)
            }
        }
        .padding(4)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(colorScheme == .dark
                      ? Color(red: 0.105, green: 0.11, blue: 0.14)
                      : Color.white)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(
                    colorScheme == .dark ? Color.white.opacity(0.13) : Color.black.opacity(0.07),
                    lineWidth: 0.8
                )
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .accessibilityElement(children: .contain)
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
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? Color.primary : Color.secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .background {
                if selected {
                    Capsule()
                        .fill(accent.opacity(colorScheme == .dark ? 0.24 : 0.15))
                        .overlay {
                            if modeIsNeuro(title: title) {
                                Capsule()
                                    .stroke(
                                        AngularGradient(
                                            colors: [
                                                Color(red: 0.96, green: 0.24, blue: 0.27),
                                                Color(red: 1.00, green: 0.78, blue: 0.22),
                                                Color(red: 0.20, green: 0.48, blue: 0.96),
                                                Color(red: 0.58, green: 0.30, blue: 0.88),
                                                Color(red: 0.96, green: 0.24, blue: 0.27)
                                            ],
                                            center: .center,
                                            startAngle: .degrees(gradientRotation),
                                            endAngle: .degrees(gradientRotation + 360)
                                        ),
                                        lineWidth: 1.7
                                    )
                            }
                        }
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isTransitioning)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func modeIsNeuro(title: String) -> Bool {
        title == "Нейроотчёт"
    }
}
