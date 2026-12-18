import AppKit
import SwiftUI

struct OnboardingView: View {
    let onComplete: () -> Void

    var body: some View {
        ZStack {
            LiquidGlassBackdrop()

            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("See where your study day actually died.")
                        .font(.title2.weight(.bold))
                    Text("DayAutopsy compares your live app & browser telemetry against an ideal Reference Twin — 100% locally on your Mac.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 14) {
                    onboardingRow(
                        icon: "lock.shield",
                        tint: .green,
                        title: "100% Local-First Privacy",
                        detail: "All app switches and URLs stay on your Mac. Zero cloud servers or analytics."
                    )
                    onboardingRow(
                        icon: "chart.bar.xaxis",
                        tint: .blue,
                        title: "Live Menu Bar Pulse",
                        detail: "Keep an eye on ● Focus, ○ Drift, and ↗ Attention Escapes without leaving your work."
                    )
                    onboardingRow(
                        icon: "safari",
                        tint: .orange,
                        title: "Optional Browser Domain Tracking",
                        detail: "Allow Automation for Safari, Chrome, Arc, Brave, or Helium so study domains are separated from drift tabs."
                    )
                }
                .padding(16)
                .liquidGlassCard(cornerRadius: 18)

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
                    .keyboardShortcut(.defaultAction)
                }
            }
            .padding(24)
        }
        .frame(width: 500)
    }

    private func onboardingRow(icon: String, tint: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)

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
