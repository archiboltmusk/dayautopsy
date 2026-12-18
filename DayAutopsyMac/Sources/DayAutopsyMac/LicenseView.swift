import SwiftUI

struct LicenseView: View {
    @ObservedObject var licenseManager: LicenseManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            LiquidGlassBackdrop()

            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("DayAutopsy License")
                            .font(.title3.weight(.semibold))
                        Text("Current plan: \(licenseManager.tier.rawValue)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(licenseManager.tier.rawValue.uppercased())
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(licenseManager.isPro ? .green : .secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .liquidGlassCapsule(tint: licenseManager.isPro ? .green : nil)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("Included in Pro (One-Time Purchase)")
                        .font(.subheadline.weight(.medium))
                    featureLine("Reference Twin ideal-day comparison track")
                    featureLine("Cumulative Ghost Pacer twin curve")
                    featureLine("30-day local history & receipt export")
                    featureLine("Custom anchor & distraction rules")
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .liquidGlassCard(cornerRadius: 16)

                VStack(alignment: .leading, spacing: 8) {
                    TextField("DA-PRO-XXXX-XXXX", text: $licenseManager.keyDraft)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(.body, design: .monospaced))

                    if !licenseManager.statusMessage.isEmpty {
                        Text(licenseManager.statusMessage)
                            .font(.caption)
                            .foregroundStyle(licenseManager.isPro ? .green : .orange)
                    }
                }

                HStack {
                    if licenseManager.isPro {
                        Button("Deactivate", role: .destructive) {
                            licenseManager.deactivate()
                        }
                        .liquidGlassButton()
                    }

                    Spacer()

                    Button("Close") {
                        dismiss()
                    }
                    .liquidGlassButton()

                    Button("Activate") {
                        licenseManager.activate(rawKey: licenseManager.keyDraft)
                    }
                    .liquidGlassButton(prominent: true)
                    .disabled(licenseManager.keyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(22)
        }
        .frame(width: 440)
    }

    private func featureLine(_ text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill")
                .font(.caption)
                .foregroundStyle(.green)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
