import SwiftUI

struct LicenseView: View {
    @ObservedObject var licenseManager: LicenseManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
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
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(licenseManager.isPro ? Color.green.opacity(0.18) : Color.secondary.opacity(0.15)))
                    .foregroundStyle(licenseManager.isPro ? .green : .secondary)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Included in Pro (One-Time Purchase)")
                    .font(.subheadline.weight(.medium))
                featureLine("Reference Twin ideal-day comparison track")
                featureLine("Unlimited local history beyond today")
                featureLine("PDF / CSV weekly autopsy exports (upcoming)")
                featureLine("Custom anchor & distraction rules (upcoming)")
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )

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
                    .buttonStyle(.bordered)
                }

                Spacer()

                Button("Close") {
                    dismiss()
                }
                .buttonStyle(.bordered)

                Button("Activate") {
                    licenseManager.activate(rawKey: licenseManager.keyDraft)
                }
                .buttonStyle(.borderedProminent)
                .disabled(licenseManager.keyDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 420)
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
