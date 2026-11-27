import SwiftUI
import TokenCore

/// Floating always-on-top Picture-in-Picture telemetry pill (`⌘⇧M`).
struct FloatingHUDView: View {
    @ObservedObject var model: TokenPilotViewModel
    var onOpenPopover: () -> Void
    var onClose: () -> Void

    @State private var isHovered = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    private var language: TokenPilotLanguage {
        model.settings.localization.language
    }

    private var featuredItem: CapacityDisplayItem? {
        let items = capacityDisplayItems(
            assessments: model.capacityAssessments,
            presentations: model.capacityPresentations,
            percentDisplay: model.settings.capacityPercentDisplay
        )
        let sorted = items.sorted { capacityDisplayRank($0) > capacityDisplayRank($1) }
        if let selected = model.selectedOverviewHeroProvider,
           let matched = sorted.first(where: { $0.provider == selected }) {
            return matched
        }
        return sorted.first
    }

    private var hudAccent: Color {
        if let item = featuredItem {
            return palette.accent(for: item.provider)
        }
        if let firstProvider = model.overviewSnapshots.first?.provider {
            return palette.accent(for: firstProvider)
        }
        return palette.status(.goal)
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        ZStack(alignment: .topTrailing) {
            contentRow
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(width: 264, height: 66, alignment: .leading)
                .background {
                    RadialGradient(
                        colors: [
                            hudAccent.opacity(colorScheme == .dark ? 0.22 : 0.12),
                            .clear
                        ],
                        center: .topTrailing,
                        startRadius: 4,
                        endRadius: 150
                    )
                    .allowsHitTesting(false)
                }
                .clipShape(shape)
                .glassSurface(cornerRadius: 20, surface: .cardElevated)

            if isHovered {
                HStack(spacing: 4) {
                    hudOverlayButton(systemImage: "arrow.up.left.and.arrow.down.right", label: model.t("Open TokenPilot"), action: onOpenPopover)
                    hudOverlayButton(systemImage: "xmark", label: model.t("Close HUD"), action: onClose)
                }
                .padding(6)
                .transition(.opacity)
            }
        }
        .frame(width: 264, height: 66)
        .onHover { hovering in
            isHovered = hovering
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    @ViewBuilder
    private var contentRow: some View {
        if let item = featuredItem {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(hudAccent.opacity(colorScheme == .dark ? 0.24 : 0.14))
                        .frame(width: 30, height: 30)
                    ProviderSignatureMark(provider: item.provider, size: 24)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title(language: language))
                        .font(TokenPilotDesign.Typography.captionStrong)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)

                    if let progressPercent = item.progressPercent {
                        CockpitSegmentedBar(
                            percent: progressPercent,
                            color: item.progressColor,
                            height: 4.5,
                            showThresholdTicks: false,
                            accessibilityLabel: item.title(language: language),
                            accessibilityValue: item.progressAccessibilityValue(language: language)
                        )
                    }

                    hudMetaLine(for: item)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .trailing, spacing: 1) {
                    Text(primaryHUDFigure(for: item))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(item.valueColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    Text(primaryHUDSubLabel(for: item))
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(palette.text(.tertiary))
                        .lineLimit(1)
                }
                .fixedSize(horizontal: true, vertical: false)
            }
        } else {
            HStack(spacing: 10) {
                TokenPilotBrandMark()
                    .frame(width: 26, height: 26)

                VStack(alignment: .leading, spacing: 2) {
                    Text(model.t("TokenPilot"))
                        .font(TokenPilotDesign.Typography.captionStrong)
                        .foregroundStyle(palette.text(.primary))
                    Text(model.menuBarTitle)
                        .font(TokenPilotDesign.Typography.micro)
                        .monospacedDigit()
                        .foregroundStyle(palette.text(.secondary))
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private func hudMetaLine(for item: CapacityDisplayItem) -> some View {
        if let resetAt = item.resetAt, resetAt > Date() {
            HStack(spacing: 3) {
                Image(systemName: "clock")
                    .font(.system(size: 8, weight: .semibold))
                LiveResetCountdown(resetAt: resetAt)
            }
            .font(TokenPilotDesign.Typography.micro)
            .foregroundStyle(palette.text(.secondary))
            .lineLimit(1)
        } else {
            let todayTokens = model.overviewUsage.metrics.totalTokens
            Text(
                todayTokens > 0
                    ? "\(TokenPilotFormatters.compactNumber(todayTokens)) \(localized("tok", language: language))"
                    : item.provenanceLabel(language: language)
            )
            .font(TokenPilotDesign.Typography.micro)
            .monospacedDigit()
            .foregroundStyle(palette.text(.tertiary))
            .lineLimit(1)
        }
    }

    private func primaryHUDFigure(for item: CapacityDisplayItem) -> String {
        if let shown = item.shownPercent {
            return "\(shown)%"
        }
        return item.primaryValue(language: language)
    }

    private func primaryHUDSubLabel(for item: CapacityDisplayItem) -> String {
        if item.shownPercent != nil {
            return localized(model.settings.capacityPercentDisplay == .used ? "used" : "left", language: language)
        }
        return item.seriesLabel(language: language)
    }

    private func hudOverlayButton(systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(palette.text(.primary))
                .frame(width: 18, height: 18)
                .background(
                    Circle()
                        .fill(colorScheme == .dark ? Color.black.opacity(0.65) : Color.white.opacity(0.92))
                )
                .overlay(
                    Circle()
                        .stroke(palette.borderColor(emphasized: true), lineWidth: 0.75)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .help(label)
    }

    private var accessibilitySummary: String {
        if let item = featuredItem {
            return "\(item.title(language: language)), \(item.primaryValue(language: language))"
        }
        return model.menuBarAccessibilityLabel
    }
}
