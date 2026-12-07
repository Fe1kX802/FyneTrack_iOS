import SwiftUI
import UIKit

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
            Capsule().fill(Color(uiColor: .secondarySystemGroupedBackground))
        }
        .overlay {
            Capsule().strokeBorder(Color(uiColor: .separator).opacity(0.35), lineWidth: 0.7)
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
    @ViewBuilder let label: () -> Label

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var waveProgress = 0.0
    @State private var gradientRotation = 0.0

    init(
        action: @escaping () -> Void,
        height: CGFloat = 58,
        isDisabled: Bool = false,
        @ViewBuilder label: @escaping () -> Label
    ) {
        self.action = action
        self.height = height
        self.isDisabled = isDisabled
        self.label = label
    }

    var body: some View {
        Button {
            guard !isDisabled else { return }
            guard !reduceMotion else {
                action()
                return
            }

            waveProgress = 0
            gradientRotation = 0
            withAnimation(.easeOut(duration: 1.15)) {
                waveProgress = 1
                gradientRotation = 360
            }

            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(240))
                action()
                try? await Task.sleep(for: .milliseconds(960))
                waveProgress = 0
                gradientRotation = 0
            }
        } label: {
            ZStack {
                label()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                Capsule()
                    .fill(
                        RadialGradient(
                            colors: [
                                Color.white.opacity(0.48 * sin(.pi * waveProgress)),
                                Color(hex: 0xA78BFA).opacity(0.30 * sin(.pi * waveProgress)),
                                .clear
                            ],
                            center: .center,
                            startRadius: 2,
                            endRadius: 180
                        )
                    )
                    .blendMode(.screen)
                    .allowsHitTesting(false)

                Capsule()
                    .strokeBorder(
                        AngularGradient(
                            colors: [
                                Color.white,
                                Color(hex: 0xFFCB75),
                                Color(hex: 0xFF6D9A),
                                Color(hex: 0x8A7BFF),
                                Color(hex: 0x69D8FF),
                                Color.white
                            ],
                            center: .center,
                            startAngle: .degrees(gradientRotation),
                            endAngle: .degrees(gradientRotation + 360)
                        ),
                        lineWidth: 2.5
                    )
                    .opacity(sin(.pi * waveProgress) * 0.98)
                    .shadow(color: Color(hex: 0x9B7BFF).opacity(sin(.pi * waveProgress) * 0.8), radius: 15)
                    .allowsHitTesting(false)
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
