import SwiftUI
import TokenCore

enum ShareCardTheme: String, CaseIterable, Identifiable {
    case dark
    case aurora
    case light

    var id: String { rawValue }

    var labelKey: String {
        switch self {
        case .dark: return "Dark"
        case .aurora: return "Aurora"
        case .light: return "Light"
        }
    }
}

/// Fixed-canvas summary card exported to PNG via `ImageRenderer` for sharing on X / Threads.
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

    private var isDarkSurface: Bool {
        theme != .light
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
    }

    private var cardBackground: LinearGradient {
        switch theme {
        case .dark:
            return LinearGradient(
                colors: [
                    Color(red: 0x08 / 255, green: 0x0A / 255, blue: 0x0F / 255),
                    Color(red: 0x0D / 255, green: 0x12 / 255, blue: 0x1B / 255),
                    Color(red: 0x11 / 255, green: 0x18 / 255, blue: 0x24 / 255)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .aurora:
            return LinearGradient(
                colors: [
                    Color(red: 0x07 / 255, green: 0x07 / 255, blue: 0x13 / 255),
                    Color(red: 0x12 / 255, green: 0x10 / 255, blue: 0x29 / 255),
                    Color(red: 0x0A / 255, green: 0x1B / 255, blue: 0x27 / 255)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .light:
            return LinearGradient(
                colors: [
                    Color(red: 0xFC / 255, green: 0xFD / 255, blue: 0xFE / 255),
                    Color(red: 0xF4 / 255, green: 0xF7 / 255, blue: 0xFB / 255),
                    Color(red: 0xEA / 255, green: 0xEF / 255, blue: 0xF6 / 255)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var panelFill: Color {
        switch theme {
        case .dark:
            return Color(red: 0x13 / 255, green: 0x1A / 255, blue: 0x27 / 255).opacity(0.92)
        case .aurora:
            return Color(red: 0x12 / 255, green: 0x14 / 255, blue: 0x2A / 255).opacity(0.88)
        case .light:
            return Color.white.opacity(0.92)
        }
    }

    private var heroBandFill: LinearGradient {
        switch theme {
        case .dark:
            return LinearGradient(
                colors: [
                    Color(red: 0x16 / 255, green: 0x1F / 255, blue: 0x2F / 255),
                    Color(red: 0x11 / 255, green: 0x17 / 255, blue: 0x23 / 255)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .aurora:
            return LinearGradient(
                colors: [
                    Color(red: 0x19 / 255, green: 0x17 / 255, blue: 0x38 / 255),
                    Color(red: 0x0E / 255, green: 0x19 / 255, blue: 0x2C / 255)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        case .light:
            return LinearGradient(
                colors: [
                    Color.white,
                    Color(red: 0xF6 / 255, green: 0xF9 / 255, blue: 0xFC / 255)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var borderColor: Color {
        switch theme {
        case .dark:
            return Color.white.opacity(0.09)
        case .aurora:
            return Color(red: 0xA7 / 255, green: 0x8B / 255, blue: 0xFA / 255).opacity(0.22)
        case .light:
            return Color(red: 0xCB / 255, green: 0xD5 / 255, blue: 0xE1 / 255).opacity(0.9)
        }
    }

    private var specularRimStroke: LinearGradient {
        LinearGradient(
            colors: [
                Color.white.opacity(isDarkSurface ? (theme == .aurora ? 0.24 : 0.18) : 0.75),
                borderColor
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var baselineColor: Color {
        isDarkSurface
            ? Color.white.opacity(0.14)
            : Color(red: 0x94 / 255, green: 0xA3 / 255, blue: 0xB8 / 255).opacity(0.5)
    }

    private var primaryText: Color {
        isDarkSurface
            ? Color(red: 0xF7 / 255, green: 0xF8 / 255, blue: 0xFA / 255)
            : Color(red: 0x0F / 255, green: 0x17 / 255, blue: 0x2A / 255)
    }

    private var secondaryText: Color {
        isDarkSurface
            ? Color.white.opacity(0.64)
            : Color(red: 0x47 / 255, green: 0x55 / 255, blue: 0x69 / 255)
    }

    private var subtleTrackFill: Color {
        isDarkSurface
            ? Color.white.opacity(0.07)
            : Color(red: 0xE2 / 255, green: 0xE8 / 255, blue: 0xF0 / 255)
    }

    private var accentPrimary: Color {
        switch theme {
        case .dark:
            return Color(red: 0x38 / 255, green: 0xBD / 255, blue: 0xF8 / 255)
        case .aurora:
            return Color(red: 0xA7 / 255, green: 0x8B / 255, blue: 0xFA / 255)
        case .light:
            return Color(red: 0x02 / 255, green: 0x84 / 255, blue: 0xC7 / 255)
        }
    }

    private var accentSecondary: Color {
        switch theme {
        case .dark:
            return Color(red: 0x10 / 255, green: 0xB9 / 255, blue: 0x81 / 255)
        case .aurora:
            return Color(red: 0x34 / 255, green: 0xD3 / 255, blue: 0x99 / 255)
        case .light:
            return Color(red: 0x05 / 255, green: 0x96 / 255, blue: 0x69 / 255)
        }
    }

    private var auroraCyan: Color {
        Color(red: 0x38 / 255, green: 0xBD / 255, blue: 0xF8 / 255)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            headerRow
            heroBand
            detailColumns
            footerSection
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 18)
        .frame(width: 560)
        .background {
            ZStack(alignment: .topTrailing) {
                cardBackground
                RadialGradient(
                    colors: [
                        accentPrimary.opacity(theme == .aurora ? 0.24 : (isDarkSurface ? 0.14 : 0.08)),
                        accentSecondary.opacity(theme == .aurora ? 0.12 : (isDarkSurface ? 0.07 : 0.04)),
                        .clear
                    ],
                    center: .topTrailing,
                    startRadius: 12,
                    endRadius: 340
                )
                if theme == .aurora {
                    RadialGradient(
                        colors: [auroraCyan.opacity(0.15), .clear],
                        center: .bottomLeading,
                        startRadius: 8,
                        endRadius: 280
                    )
                }
            }
        }
        .clipShape(cardShape)
        .overlay(
            cardShape
                .strokeBorder(specularRimStroke, lineWidth: 1)
        )
        .foregroundStyle(primaryText)
    }

    private var headerRow: some View {
        HStack(spacing: 10) {
            TokenPilotBrandMark()
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 1.5) {
                Text("TokenPilot")
                    .font(.system(size: 15.5, weight: .bold, design: .rounded))
                    .foregroundStyle(primaryText)
                Text(t("Local-first · Private"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(secondaryText)
            }

            Spacer(minLength: 8)

            if data.isSampleData {
                Text(t("MOCK"))
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(Capsule().fill(Color.orange.opacity(isDarkSurface ? 0.22 : 0.16)))
                    .overlay(Capsule().strokeBorder(Color.orange.opacity(0.6), lineWidth: 0.75))
                    .foregroundStyle(Color.orange)
            }

            Text(t(data.period.label))
                .font(.system(size: 10.5, weight: .semibold))
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(accentPrimary.opacity(isDarkSurface ? 0.16 : 0.12)))
                .overlay(Capsule().strokeBorder(accentPrimary.opacity(0.42), lineWidth: 0.75))
                .foregroundStyle(accentPrimary)
        }
    }

    private var heroBand: some View {
        let heroShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return HStack(alignment: .center, spacing: 18) {
            VStack(alignment: .leading, spacing: 3) {
                Text(t("Total tokens"))
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(secondaryText)
                    .lineLimit(1)

                Text(TokenPilotFormatters.compactNumber(data.totalTokens))
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .tracking(-1.0)
                    .monospacedDigit()
                    .foregroundStyle(
                        LinearGradient(
                            colors: [primaryText, accentPrimary],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .frame(minWidth: 152, alignment: .leading)

            HStack(spacing: 0) {
                heroMetricCell(
                    title: t("Est. cost"),
                    value: data.estimatedCostUSD > 0 ? TokenPilotFormatters.cost(data.estimatedCostUSD, currency: currency) : "—"
                )
                heroDivider
                heroMetricCell(
                    title: t("Cache hit rate"),
                    value: data.cacheHitRate.map { "\(Int(($0 * 100).rounded()))%" } ?? "—",
                    accentColor: accentSecondary
                )
                heroDivider
                heroMetricCell(
                    title: t("Streak"),
                    value: data.activeStreakDays > 0 ? "\(data.activeStreakDays)d" : "—",
                    accentColor: accentPrimary
                )
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .background(
            heroShape
                .fill(heroBandFill)
        )
        .overlay(
            heroShape
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(isDarkSurface ? (theme == .aurora ? 0.22 : 0.14) : 0.8),
                            borderColor
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.9
                )
        )
    }

    private var heroDivider: some View {
        Rectangle()
            .fill(borderColor.opacity(0.6))
            .frame(width: 1, height: 30)
    }

    private func heroMetricCell(title: String, value: String, accentColor: Color? = nil) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(value)
                .font(.system(size: 15.5, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(accentColor ?? primaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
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
        let maxFraction = data.dailyBars.map(\.fraction).max() ?? 0
        return VStack(alignment: .leading, spacing: 10) {
            Text(t("7-day activity"))
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(primaryText.opacity(0.88))

            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    ShareCardMidlineRule(color: borderColor.opacity(0.75))
                        .frame(height: 1)
                        .padding(.bottom, 26)

                    HStack(alignment: .bottom, spacing: 8) {
                        ForEach(data.dailyBars) { bar in
                            let isPeak = bar.fraction > 0 && bar.fraction == maxFraction
                            VStack(spacing: 3) {
                                if isPeak {
                                    Circle()
                                        .fill(accentSecondary)
                                        .frame(width: 4, height: 4)
                                } else {
                                    Color.clear.frame(width: 4, height: 4)
                                }

                                ZStack(alignment: .bottom) {
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(subtleTrackFill)
                                        .frame(height: 52)
                                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                                        .fill(
                                            LinearGradient(
                                                colors: isPeak
                                                    ? [accentSecondary, accentPrimary]
                                                    : [accentPrimary, accentSecondary.opacity(0.78)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .frame(height: max(bar.fraction > 0 ? 52 * CGFloat(bar.fraction) : 4, 4))
                                        .opacity(bar.fraction > 0 ? (isPeak ? 1.0 : 0.85) : 0.25)
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }

                Rectangle()
                    .fill(baselineColor)
                    .frame(height: 0.5)
                    .padding(.top, 3)

                HStack(spacing: 8) {
                    ForEach(data.dailyBars) { bar in
                        Text(LocalizedDateLabels.weekday(englishAbbreviation: bar.label, language: language))
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(secondaryText)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.top, 4)
            }
        }
        .padding(13)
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
                .foregroundStyle(primaryText.opacity(0.88))

            if data.topModels.isEmpty {
                Text(t("No data"))
                    .font(.system(size: 11))
                    .foregroundStyle(secondaryText)
                    .frame(maxWidth: .infinity, minHeight: 74, alignment: .center)
            } else {
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(data.topModels) { modelShare in
                        let percent = Int((modelShare.share * 100).rounded())
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(modelShare.name)
                                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                                    .foregroundStyle(primaryText)
                                    .lineLimit(1)
                                    .truncationMode(.middle)

                                Spacer(minLength: 4)

                                HStack(spacing: 4) {
                                    Text(TokenPilotFormatters.compactNumber(modelShare.tokens))
                                        .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                        .monospacedDigit()
                                        .foregroundStyle(accentPrimary)

                                    Text("\(percent)%")
                                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                        .monospacedDigit()
                                        .foregroundStyle(secondaryText)
                                }
                            }

                            GeometryReader { proxy in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(subtleTrackFill)
                                    Capsule()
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
                            .frame(height: 6)
                        }
                    }
                }
                .frame(minHeight: 74, alignment: .top)
            }
        }
        .padding(13)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(panelFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(borderColor, lineWidth: 0.75)
        )
    }

    private var footerSection: some View {
        VStack(spacing: 8) {
            Rectangle()
                .fill(borderColor.opacity(0.55))
                .frame(height: 0.75)

            HStack(spacing: 8) {
                Text(t("No file paths, project names, or prompts included."))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(secondaryText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Spacer(minLength: 8)

                Text("TokenPilot · github.com/eowlsdh/TokenPilot")
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(accentPrimary.opacity(0.92))
                    .lineLimit(1)

                Text(formattedDateStamp)
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(secondaryText)
                    .lineLimit(1)
            }
        }
    }

    private var formattedDateStamp: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: data.generatedAt)
    }
}

private struct ShareCardMidlineRule: View {
    let color: Color

    var body: some View {
        GeometryReader { proxy in
            Path { path in
                let y = proxy.size.height / 2
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: proxy.size.width, y: y))
            }
            .stroke(color, style: StrokeStyle(lineWidth: 0.75, dash: [3, 3]))
        }
    }
}
