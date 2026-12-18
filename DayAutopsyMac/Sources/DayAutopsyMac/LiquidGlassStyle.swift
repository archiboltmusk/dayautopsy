import SwiftUI

/// Ambient atmospheric backdrop so Liquid Glass surfaces have subtle depth to refract.
struct LiquidGlassBackdrop: View {
    @Environment(\.colorScheme) private var colorScheme
    private var circadian: CircadianPhase { CircadianPhase.current() }

    var body: some View {
        let blooms = circadian.bloomColors
        ZStack {
            LinearGradient(
                colors: colorScheme == .dark
                    ? [
                        Color(red: 0.05, green: 0.06, blue: 0.09),
                        Color(red: 0.04, green: 0.05, blue: 0.07),
                        Color(red: 0.06, green: 0.07, blue: 0.10)
                    ]
                    : [
                        Color(red: 0.94, green: 0.96, blue: 0.99),
                        Color(red: 0.96, green: 0.97, blue: 0.99),
                        Color(red: 0.93, green: 0.95, blue: 0.98)
                    ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            // Subtle circadian-shifted color blooms for calm glass refraction
            RadialGradient(
                colors: [blooms.primary.opacity(colorScheme == .dark ? 0.14 : 0.09), .clear],
                center: .topLeading,
                startRadius: 20,
                endRadius: 440
            )
            RadialGradient(
                colors: [blooms.secondary.opacity(colorScheme == .dark ? 0.16 : 0.10), .clear],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 480
            )
            RadialGradient(
                colors: [circadian.accentColor.opacity(colorScheme == .dark ? 0.09 : 0.06), .clear],
                center: .bottom,
                startRadius: 40,
                endRadius: 520
            )
        }
        .ignoresSafeArea()
    }
}

private struct LiquidGlassCardModifier: ViewModifier {
    let cornerRadius: CGFloat
    let tint: Color?

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            content
                .glassEffect(
                    tint != nil ? .regular.tint(tint!.opacity(0.18)) : .regular,
                    in: shape
                )
        } else {
            content
                .background {
                    shape
                        .fill(.ultraThinMaterial)
                        .overlay {
                            if let tint {
                                shape.fill(tint.opacity(0.06))
                            }
                        }
                }
                .overlay {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.28),
                                Color.white.opacity(0.06),
                                Color.black.opacity(0.12)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                }
                .shadow(color: .black.opacity(0.18), radius: 14, x: 0, y: 6)
        }
    }
}

private struct LiquidGlassCapsuleModifier: ViewModifier {
    let tint: Color?
    let interactive: Bool

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            let base = tint != nil ? Glass.regular.tint(tint!.opacity(0.24)) : Glass.regular
            content
                .glassEffect(interactive ? base.interactive() : base, in: .capsule)
        } else {
            content
                .background {
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay {
                            if let tint {
                                Capsule().fill(tint.opacity(0.14))
                            }
                        }
                }
                .overlay {
                    Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 0.8)
                }
        }
    }
}

private struct LiquidGlassButtonStyleModifier: ViewModifier {
    let prominent: Bool

    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            if prominent {
                content.buttonStyle(.glassProminent)
            } else {
                content.buttonStyle(.glass)
            }
        } else {
            if prominent {
                content.buttonStyle(.borderedProminent)
            } else {
                content.buttonStyle(.bordered)
            }
        }
    }
}

extension View {
    func liquidGlassCard(cornerRadius: CGFloat = 18, tint: Color? = nil) -> some View {
        modifier(LiquidGlassCardModifier(cornerRadius: cornerRadius, tint: tint))
    }

    func liquidGlassCapsule(tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(LiquidGlassCapsuleModifier(tint: tint, interactive: interactive))
    }

    func liquidGlassButton(prominent: Bool = false) -> some View {
        modifier(LiquidGlassButtonStyleModifier(prominent: prominent))
    }
}
