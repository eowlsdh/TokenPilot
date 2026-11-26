import SwiftUI
import TokenCore

/// Fixed-canvas dark cockpit summary card exported to PNG via `ImageRenderer`.
/// Uses opaque fills and vector gradients rather than `glassEffect` or `VisualEffectBackground`,
/// because off-screen `ImageRenderer` drops system blur/glass layers.
struct UsageShareCardView: View {
    let data: UsageShareCardData
    let language: TokenPilotLanguage

    private func t(_ key: String) -> String {
        TokenPilotLocalizer.localized(key, language: language)
    }

    private let cardBackground = LinearGradient(
        colors: [
            Color(red: 0x0D / 255, green: 0x11 / 255, blue: 0x17 / 255),
            Color(red: 0x13 / 255, green: 0x19 / 255, blue: 0x24 / 255),
            Color(red: 0x16 / 255, green: 0x1B / 255, blue: 0x26 / 255)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    private let panelFill = Color(red: 0x18 / 255, green: 0x20 / 255, blue: 0x2E / 255)
    private let borderColor = Color(red: 0x33 / 255, green: 0x41 / 255, blue: 0x55 / 255).opacity(0.45)
    private let accentCyan = Color(red: 0x38 / 255, green: 0xBD / 255, blue: 0xF8 / 255)
    private let accentIndigo = Color(red: 0x63 / 255, green: 0x66 / 255, blue: 0xF1 / 255)

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            headerRow
            kpiStrip
            detailColumns
            footerRow
        }
        .padding(22)
        .frame(width: 560)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(cardBackground)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(borderColor, lineWidth: 1)
        )
        .foregroundStyle(Color(red: 0xF8 / 255, green: 0xFA / 255, blue: 0xFC / 255))
    }

    private var headerRow: some View {
        HStack(spacing: 10) {
            TokenPilotBrandMark()
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text("TokenPilot")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(t("Local-first · Private"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.62))
            }

            Spacer(minLength: 8)

            if data.isSampleData {
                Text(t("MOCK"))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.orange.opacity(0.22)))
                    .overlay(Capsule().strokeBorder(Color.orange.opacity(0.6), lineWidth: 0.75))
                    .foregroundStyle(Color.orange)
            }

            Text(t(data.period.label))
                .font(.system(size: 11, weight: .semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(accentCyan.opacity(0.16)))
                .overlay(Capsule().strokeBorder(accentCyan.opacity(0.45), lineWidth: 0.75))
                .foregroundStyle(accentCyan)
        }
    }

    private var kpiStrip: some View {
        HStack(spacing: 10) {
            kpiTile(
                title: t("Total tokens"),
                value: TokenPilotFormatters.compactNumber(data.totalTokens),
                highlight: true
            )
            kpiTile(
                title: t("Est. cost"),
                value: data.estimatedCostUSD > 0 ? TokenPilotFormatters.cost(data.estimatedCostUSD) : "—"
            )
            kpiTile(
                title: t("Cache hit rate"),
                value: data.cacheHitRate.map { "\(Int(($0 * 100).rounded()))%" } ?? "—"
            )
            kpiTile(
                title: t("Streak"),
                value: data.activeStreakDays > 0 ? "\(data.activeStreakDays)d" : "—"
            )
        }
    }

    private func kpiTile(title: String, value: String, highlight: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.64))
                .lineLimit(1)
            Text(value)
                .font(.system(size: 18, weight: .bold, design: .monospaced))
                .foregroundStyle(highlight ? accentCyan : Color.white)
                .lineLimit(1)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(panelFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(borderColor, lineWidth: 0.75)
        )
    }

    private var detailColumns: some View {
        HStack(alignment: .top, spacing: 12) {
            weeklyActivityPanel
                .frame(maxWidth: .infinity)
            topModelsPanel
                .frame(maxWidth: .infinity)
        }
    }

    private var weeklyActivityPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(t("7-day activity"))
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.78))

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(data.dailyBars) { bar in
                    VStack(spacing: 5) {
                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(Color.white.opacity(0.06))
                                .frame(height: 58)
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [accentCyan, accentIndigo],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(height: max(bar.fraction > 0 ? 58 * CGFloat(bar.fraction) : 4, 4))
                                .opacity(bar.fraction > 0 ? 0.95 : 0.25)
                        }
                        Text(bar.label)
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(Color.white.opacity(0.55))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(panelFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(borderColor, lineWidth: 0.75)
        )
    }

    private var topModelsPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(t("Top models"))
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.78))

            if data.topModels.isEmpty {
                Text(t("No data"))
                    .font(.system(size: 11))
                    .foregroundStyle(Color.white.opacity(0.5))
                    .frame(maxWidth: .infinity, minHeight: 74, alignment: .center)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(data.topModels) { modelShare in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(modelShare.name)
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: 4)
                                Text(TokenPilotFormatters.compactNumber(modelShare.tokens))
                                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundStyle(accentCyan)
                            }
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                        .fill(Color.white.opacity(0.08))
                                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [accentCyan, accentIndigo],
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .frame(width: max(proxy.size.width * CGFloat(modelShare.share), 6))
                                }
                            }
                            .frame(height: 5)
                        }
                    }
                }
                .frame(minHeight: 74, alignment: .top)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(panelFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(borderColor, lineWidth: 0.75)
        )
    }

    private var footerRow: some View {
        HStack {
            Text(t("No file paths, project names, or prompts included."))
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.52))
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(formattedDateStamp)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(Color.white.opacity(0.52))
        }
    }

    private var formattedDateStamp: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: data.generatedAt)
    }
}
