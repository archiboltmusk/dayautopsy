import AppKit
import SwiftUI

struct OnboardingView: View {
    let onComplete: () -> Void

    var body: some View {
        ZStack {
            LiquidGlassBackdrop()

            VStack(spacing: 0) {
                // Full-bleed hero artwork header
                ZStack(alignment: .bottomLeading) {
                    if let hero = AppIconProvider.shared.bundledImage(named: "OnboardingHero") {
                        Image(nsImage: hero)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(height: 196)
                            .clipped()
                    } else {
                        LinearGradient(
                            colors: [
                                Color(red: 0.04, green: 0.10, blue: 0.14),
                                Color(red: 0.03, green: 0.05, blue: 0.09)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        .frame(height: 196)
                    }

                    LinearGradient(
                        colors: [.clear, Color.black.opacity(0.75)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 110)

                    HStack(spacing: 12) {
                        BrandMarkView(size: 38)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("DayAutopsy")
                                .font(.title2.weight(.bold))
                                .foregroundStyle(.white)
                            Text("See where your study day actually died.")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.white.opacity(0.78))
                        }
                    }
                    .padding(20)
                }

                // Clean body content
                VStack(alignment: .leading, spacing: 18) {
                    Text("DayAutopsy compares your live app and browser telemetry side-by-side against an ideal Reference Twin — 100% locally on your Mac.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .leading, spacing: 14) {
                        onboardingRow(
                            icon: "lock.shield.fill",
                            tint: .green,
                            title: "Zero Cloud. Zero Screenshots.",
                            detail: "Every switch and domain stays exclusively on your Mac. No Screen Recording permission required."
                        )
                        onboardingRow(
                            icon: "waveform.path.ecg",
                            tint: .cyan,
                            title: "Live Menu Bar Pulse",
                            detail: "Glance at your Focus Score and active block (● Focus, ○ AFK, ↗ Escapes) without leaving your work."
                        )
                        onboardingRow(
                            icon: "safari.fill",
                            tint: .orange,
                            title: "Context-Aware Browser Tracking",
                            detail: "Allow Automation for Helium, Safari, Chrome, Arc, Brave, or Edge so YouTube lectures count as Deep Focus."
                        )
                    }
                    .padding(16)
                    .liquidGlassCard(cornerRadius: 16)

                    HStack {
                        Button("Open Automation Settings") {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                        .liquidGlassButton()

                        Spacer()

                        Button("Start Tracking") {
                            onComplete()
                        }
                        .liquidGlassButton(prominent: true)
                        .tint(.green)
                        .keyboardShortcut(.defaultAction)
                    }
                }
                .padding(24)
            }
        }
        .frame(width: 520)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func onboardingRow(icon: String, tint: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(tint.opacity(0.14))
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 30, height: 30)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
