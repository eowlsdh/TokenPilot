import SwiftUI
import TokenCore

enum ShareCardTheme: String, CaseIterable, Identifiable {
    case dark
    case light

    var id: String { rawValue }

    var labelKey: String {
        switch self {
        case .dark: return "Dark"
        case .light: return "Light"
        }
    }
}

/// Fixed-canvas summary card exported to PNG via `ImageRenderer`.
/// Uses opaque fills and vector gradients rather than `glassEffect` or `VisualEffectBackground`,
/// because off-screen `ImageRenderer` drops system blur/glass layers.
struct UsageShareCardView: View {
    let data: UsageShareCardData
    let language: TokenPilotLanguage
    var theme: ShareCardTheme = .dark
    var currency: DisplayCurrency = .usd

    private func t(_ key: String) -> String {
        TokenPilotLocalizer.localized(key, language: language)
    }

    private var cardBackground: LinearGradient {
        switch theme {
        case .dark:
            return LinearGradient(
                colors: [
                    Color(red: 0x0D / 255, green: 0x11 / 255, blue: 0x17 / 255),
                    Color(red: 0x13 / 255, green: 0x19 / 255, blue: 0x24 / 255),
                    Color(red: 0x16 / 255, green: 0x1B / 255, blue: 0x26 / 255)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .light:
            return LinearGradient(
                colors: [
                    Color(red: 0xF8 / 255, green: 0xFA / 255, blue: 0xFC / 255),
                    Color(red: 0xF1 / 255, green: 0xF5 / 255, blue: 0xF9 / 255),
                    Color(red: 0xEA / 255, green: 0xEF / 255, blue: 0xF6 / 255)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var panelFill: Color {
        theme == .dark
            ? Color(red: 0x18 / 255, green: 0x20 / 255, blue: 0x2E / 255)
            : Color.white
    }

    private var borderColor: Color {
        theme == .dark
            ? Color(red: 0x33 / 255, green: 0x41 / 255, blue: 0x55 / 255).opacity(0.45)
            : Color(red: 0xCB / 255, green: 0xD5 / 255, blue: 0xE1 / 255).opacity(0.85)
    }

    private var primaryText: Color {
        theme == .dark
            ? Color(red: 0xF8 / 255, green: 0xFA / 255, blue: 0xFC / 255)
            : Color(red: 0x0F / 255, green: 0x17 / 255, blue: 0x2A / 255)
    }

    private var secondaryText: Color {
        theme == .dark
            ? Color.white.opacity(0.62)
            : Color(red: 0x47 / 255, green: 0x55 / 255, blue: 0x69 / 255)
    }

    private var subtleTrackFill: Color {
        theme == .dark
            ? Color.white.opacity(0.08)
            : Color(red: 0xE2 / 255, green: 0xE8 / 255, blue: 0xF0 / 255)
    }

    private var accentPrimary: Color {
        theme == .dark
            ? Color(red: 0x38 / 255, green: 0xBD / 255, blue: 0xF8 / 255)
            : Color(red: 0x25 / 255, green: 0x63 / 255, blue: 0xEB / 255)
    }

    private var accentSecondary: Color {
        theme == .dark
            ? Color(red: 0x63 / 255, green: 0x66 / 255, blue: 0xF1 / 255)
            : Color(red: 0x4F / 255, green: 0x46 / 255, blue: 0xE5 / 255)
    }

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
        .foregroundStyle(primaryText)
    }

    private var headerRow: some View {
        HStack(spacing: 10) {
            TokenPilotBrandMark()
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text("TokenPilot")
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(primaryText)
                Text(t("Local-first · Private"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(secondaryText)
            }

            Spacer(minLength: 8)

            if data.isSampleData {
                Text(t("MOCK"))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.orange.opacity(theme == .dark ? 0.22 : 0.16)))
                    .overlay(Capsule().strokeBorder(Color.orange.opacity(0.6), lineWidth: 0.75))
                    .foregroundStyle(Color.orange)
            }

            Text(t(data.period.label))
                .font(.system(size: 11, weight: .semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(accentPrimary.opacity(theme == .dark ? 0.16 : 0.12)))
                .overlay(Capsule().strokeBorder(accentPrimary.opacity(0.45), lineWidth: 0.75))
                .foregroundStyle(accentPrimary)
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
                value: data.estimatedCostUSD > 0 ? TokenPilotFormatters.cost(data.estimatedCostUSD, currency: currency) : "—"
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
                .foregroundStyle(secondaryText)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 17, weight: .bold, design: .monospaced))
                .foregroundStyle(highlight ? accentPrimary : primaryText)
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
                .foregroundStyle(primaryText.opacity(0.84))

            HStack(alignment: .bottom, spacing: 8) {
                ForEach(data.dailyBars) { bar in
                    VStack(spacing: 5) {
                        ZStack(alignment: .bottom) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(subtleTrackFill)
                                .frame(height: 58)
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [accentPrimary, accentSecondary],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                                .frame(height: max(bar.fraction > 0 ? 58 * CGFloat(bar.fraction) : 4, 4))
                                .opacity(bar.fraction > 0 ? 0.95 : 0.28)
                        }
                        Text(bar.label)
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(secondaryText)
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
                .foregroundStyle(primaryText.opacity(0.84))

            if data.topModels.isEmpty {
                Text(t("No data"))
                    .font(.system(size: 11))
                    .foregroundStyle(secondaryText)
                    .frame(maxWidth: .infinity, minHeight: 74, alignment: .center)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(data.topModels) { modelShare in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text(modelShare.name)
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundStyle(primaryText)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                                Spacer(minLength: 4)
                                Text(TokenPilotFormatters.compactNumber(modelShare.tokens))
                                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                    .monospacedDigit()
                                    .foregroundStyle(accentPrimary)
                            }
                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                        .fill(subtleTrackFill)
                                    RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: [accentPrimary, accentSecondary],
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
                .foregroundStyle(secondaryText)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(formattedDateStamp)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(secondaryText)
        }
    }

    private var formattedDateStamp: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: data.generatedAt)
    }
}
