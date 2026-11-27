import SwiftUI
import TokenCore

// MARK: - Precision Cockpit Arc Gauge

/// Calibrated 240-degree radial cockpit gauge for primary quota headroom/consumption.
struct CockpitArcGauge: View {
    let percent: Int
    let color: Color
    var accentColor: Color? = nil
    var size: CGFloat = 62
    var lineWidth: CGFloat = 5.5
    var centerLabel: String? = nil

    @Environment(\.tokenPilotSemanticPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride
    @Environment(\.accessibilityReduceTransparency) private var systemReduceTransparency
    @Environment(\.tokenPilotReduceTransparencyOverride) private var reduceTransparencyOverride

    private var reduceMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }

    private var reduceTransparency: Bool {
        reduceTransparencyOverride ?? systemReduceTransparency
    }

    private var clampedFraction: Double {
        Double(min(max(percent, 0), 100)) / 100.0
    }

    // 240° sweep starting at 150° (7 o'clock) through 390° (5 o'clock)
    private let sweepFraction: Double = 240.0 / 360.0

    var body: some View {
        ZStack {
            Canvas { context, canvasSize in
                let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                let outerRadius = min(canvasSize.width, canvasSize.height) / 2 - 1
                let innerRadius = outerRadius - 3.5

                let tickCount = 13
                for index in 0..<tickCount {
                    let progress = Double(index) / Double(tickCount - 1)
                    let angleDegrees = 150.0 + progress * 240.0
                    let angle = Angle.degrees(angleDegrees).radians
                    let start = CGPoint(
                        x: center.x + cos(angle) * innerRadius,
                        y: center.y + sin(angle) * innerRadius
                    )
                    let end = CGPoint(
                        x: center.x + cos(angle) * outerRadius,
                        y: center.y + sin(angle) * outerRadius
                    )
                    var tickPath = Path()
                    tickPath.move(to: start)
                    tickPath.addLine(to: end)

                    let isMajor = index % 3 == 0
                    let tickColor = isMajor ? palette.text(.tertiary) : palette.borderColor()
                    context.stroke(
                        tickPath,
                        with: .color(tickColor),
                        lineWidth: isMajor ? 1.2 : 0.8
                    )
                }
            }

            let ringInset = lineWidth / 2 + 5
            let ringDiameter = max(size - ringInset * 2, 16)

            Circle()
                .trim(from: 0, to: sweepFraction)
                .stroke(
                    palette.surface(.progressTrack),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .frame(width: ringDiameter, height: ringDiameter)
                .rotationEffect(.degrees(150))

            Circle()
                .trim(from: 0, to: sweepFraction * clampedFraction)
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .frame(width: ringDiameter, height: ringDiameter)
                .rotationEffect(.degrees(150))
                .shadow(color: reduceTransparency ? .clear : color.opacity(0.28), radius: 3)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: clampedFraction)

            VStack(spacing: 1) {
                if let centerLabel, !centerLabel.isEmpty {
                    Text(centerLabel)
                        .font(TokenPilotDesign.Typography.cockpitTag)
                        .monospacedDigit()
                        .foregroundStyle(palette.text(.secondary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
                if let accentColor {
                    Circle()
                        .fill(accentColor)
                        .frame(width: 4, height: 4)
                }
            }
            .frame(maxWidth: ringDiameter - lineWidth * 2 - 4)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Precision Segmented Bar

/// Telemetry bar with subtle 25% / 50% / 75% calibration ticks and VoiceOver accessibility.
struct CockpitSegmentedBar: View {
    let percent: Int
    let color: Color
    var height: CGFloat = 6
    var showThresholdTicks: Bool = true
    let accessibilityLabel: String
    let accessibilityValue: String

    @Environment(\.tokenPilotSemanticPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride

    private var reduceMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }

    private var clampedFraction: CGFloat {
        CGFloat(min(max(percent, 0), 100)) / 100.0
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: height / 2, style: .continuous)
                    .fill(palette.surface(.progressTrack))

                RoundedRectangle(cornerRadius: height / 2, style: .continuous)
                    .fill(color)
                    .frame(width: max(width * clampedFraction, clampedFraction > 0 ? height : 0))
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: clampedFraction)

                if showThresholdTicks, width > 40 {
                    ForEach([0.25, 0.50, 0.75], id: \.self) { marker in
                        Rectangle()
                            .fill(palette.surface(.card).opacity(0.68))
                            .frame(width: 1, height: height)
                            .offset(x: width * marker - 0.5)
                    }
                }
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(accessibilityValue)
    }
}

// MARK: - Cockpit Telemetry Strip

struct CockpitTelemetryCell: Identifiable {
    let id: String
    let label: String
    let value: String
    var detail: String? = nil
    var valueColor: Color? = nil
}

/// Compact 2- or 3-column recessed instrument readout strip inside hero cards.
struct CockpitTelemetryStrip: View {
    let cells: [CockpitTelemetryCell]
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        if !cells.isEmpty {
            HStack(spacing: 0) {
                ForEach(Array(cells.enumerated()), id: \.element.id) { index, cell in
                    if index > 0 {
                        Rectangle()
                            .fill(palette.separatorColor)
                            .frame(width: 0.8)
                            .padding(.vertical, TokenPilotDesign.Spacing.xs)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(cell.label)
                            .font(TokenPilotDesign.Typography.micro)
                            .foregroundStyle(palette.text(.tertiary))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)

                        Text(cell.value)
                            .font(TokenPilotDesign.Typography.metricCompact)
                            .monospacedDigit()
                            .foregroundStyle(cell.valueColor ?? palette.text(.primary))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        if let detail = cell.detail, !detail.isEmpty {
                            Text(detail)
                                .font(TokenPilotDesign.Typography.micro)
                                .monospacedDigit()
                                .foregroundStyle(palette.text(.secondary))
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, TokenPilotDesign.Spacing.md)
                    .padding(.vertical, TokenPilotDesign.Spacing.sm)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.md, style: .continuous)
                    .fill(palette.surface(.cardMuted))
            )
            .overlay(
                RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.md, style: .continuous)
                    .stroke(palette.borderColor(), lineWidth: palette.borderWidth())
            )
        }
    }
}

// MARK: - Cockpit Freshness Pill

/// Compact header status pill showing current telemetry mode (`LIVE`, `STALE`, `MOCK`, etc.).
struct CockpitFreshnessPill: View {
    let label: String
    let role: TokenPilotDesign.StatusRole
    var isLive: Bool = false

    @Environment(\.tokenPilotSemanticPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride

    private var reduceMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }

    var body: some View {
        let dotColor = palette.status(role)
        HStack(spacing: TokenPilotDesign.Spacing.xs) {
            ZStack {
                if isLive && !reduceMotion {
                    Circle()
                        .fill(dotColor.opacity(0.24))
                        .frame(width: 10, height: 10)
                }
                Circle()
                    .fill(dotColor)
                    .frame(width: 5.5, height: 5.5)
            }
            .accessibilityHidden(true)

            Text(label)
                .font(TokenPilotDesign.Typography.cockpitTag)
                .foregroundStyle(palette.text(.secondary))
                .lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(palette.surface(.chip), in: Capsule())
        .overlay(
            Capsule()
                .stroke(palette.borderColor(), lineWidth: palette.borderWidth())
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
        .help(label)
    }
}

// MARK: - Cockpit Full-Width Segmented Tab Bar

struct CockpitTabItem<Selection: Hashable>: Identifiable {
    let selection: Selection
    let title: String
    let systemImage: String

    var id: Selection { selection }
}

/// Full-width tactile cockpit switcher replacing the narrow centered native segmented control.
struct CockpitSegmentedTabBar<Selection: Hashable>: View {
    @Binding var selection: Selection
    let items: [CockpitTabItem<Selection>]

    @State private var hoveredSelection: Selection?
    @Environment(\.tokenPilotSemanticPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride

    private var reduceMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }

    var body: some View {
        HStack(spacing: 3) {
            ForEach(items) { item in
                let isSelected = selection == item.selection
                let isHovered = hoveredSelection == item.selection
                Button {
                    if reduceMotion {
                        selection = item.selection
                    } else {
                        withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                            selection = item.selection
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: item.systemImage)
                            .font(TokenPilotDesign.Typography.captionStrong)
                            .accessibilityHidden(true)

                        Text(item.title)
                            .font(TokenPilotDesign.Typography.label.weight(isSelected ? .semibold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 26)
                    .foregroundStyle(isSelected ? palette.text(.primary) : (isHovered ? palette.text(.primary) : palette.text(.secondary)))
                    .background {
                        if isSelected {
                            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous)
                                .fill(palette.surface(.cardElevated))
                                .overlay(
                                    RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous)
                                        .stroke(palette.borderColor(emphasized: true), lineWidth: palette.borderWidth())
                                )
                        } else if isHovered {
                            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous)
                                .fill(palette.surface(.chip).opacity(0.65))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusable()
                .onHover { hovering in
                    hoveredSelection = hovering ? item.selection : (hoveredSelection == item.selection ? nil : hoveredSelection)
                }
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(3)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.md, style: .continuous)
                .fill(palette.surface(.cardMuted))
        )
        .overlay(
            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.md, style: .continuous)
                .stroke(palette.borderColor(), lineWidth: palette.borderWidth())
        )
    }
}

// MARK: - Cockpit Period Switcher & Filter Pills

/// Full-width recessed cockpit period/mode switcher wrapping caller-provided `CockpitPeriodButton` rows.
struct CockpitPeriodSwitcher<Selection: Hashable, Content: View>: View {
    @Binding var selection: Selection
    var spacing: CGFloat = 3
    var padding: CGFloat = 3
    @ViewBuilder let content: (Selection, @escaping (Selection) -> Void) -> Content

    @Environment(\.tokenPilotSemanticPalette) private var palette
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride

    private var reduceMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }

    var body: some View {
        HStack(spacing: spacing) {
            content(selection) { newValue in
                if reduceMotion {
                    selection = newValue
                } else {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                        selection = newValue
                    }
                }
            }
        }
        .padding(padding)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.md, style: .continuous)
                .fill(palette.surface(.cardMuted))
        )
        .overlay(
            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.md, style: .continuous)
                .stroke(palette.borderColor(), lineWidth: palette.borderWidth())
        )
    }
}

/// Tactile cockpit switcher segment button used inside `CockpitPeriodSwitcher`.
struct CockpitPeriodButton: View {
    let title: String
    let isSelected: Bool
    var height: CGFloat = 26
    var compact: Bool = false
    let action: () -> Void

    @State private var isHovered = false
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        Button(action: action) {
            Text(title)
                .font((compact ? TokenPilotDesign.Typography.caption : TokenPilotDesign.Typography.label).weight(isSelected ? .semibold : .medium))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .foregroundStyle(isSelected || isHovered ? palette.text(.primary) : palette.text(.secondary))
                .padding(.horizontal, compact ? TokenPilotDesign.Spacing.sm : TokenPilotDesign.Spacing.xs)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background {
                    if isSelected {
                        RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous)
                            .fill(palette.surface(.cardElevated))
                            .overlay(
                                RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous)
                                    .stroke(palette.borderColor(emphasized: true), lineWidth: palette.borderWidth())
                            )
                    } else if isHovered {
                        RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous)
                            .fill(palette.surface(.chip).opacity(0.65))
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable()
        .onHover { hovering in
            isHovered = hovering
        }
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// High-contrast cockpit filter pill with optional provider signature dot.
struct CockpitFilterPill: View {
    let title: String
    var accentColor: Color? = nil
    let isSelected: Bool
    let action: () -> Void

    @State private var isHovered = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        let tint = accentColor ?? palette.status(.goal)
        Button(action: action) {
            HStack(spacing: TokenPilotDesign.Spacing.xs) {
                if let accentColor {
                    Circle()
                        .fill(accentColor)
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                }

                Text(title)
                    .font(TokenPilotDesign.Typography.caption.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected || isHovered ? palette.text(.primary) : palette.text(.secondary))
                    .lineLimit(1)
            }
            .padding(.horizontal, TokenPilotDesign.Spacing.md)
            .padding(.vertical, 5)
            .background {
                Capsule()
                    .fill(fillColor(tint: tint))
            }
            .overlay(
                Capsule()
                    .stroke(borderColor(tint: tint), lineWidth: palette.borderWidth(emphasized: isSelected))
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .focusable()
        .onHover { hovering in
            isHovered = hovering
        }
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private func fillColor(tint: Color) -> Color {
        if isSelected {
            return tint.opacity(colorScheme == .dark ? 0.22 : 0.14)
        }
        if isHovered {
            return palette.surface(.cardElevated)
        }
        return palette.surface(.chip)
    }

    private func borderColor(tint: Color) -> Color {
        if isSelected {
            return tint.opacity(colorScheme == .dark ? 0.78 : 0.65)
        }
        return palette.borderColor(emphasized: isHovered)
    }
}

/// Proportional Input / Output / Cache segmented composition bar with monospaced legend.
struct CockpitTokenCompositionBar: View {
    let inputTokens: Int
    let outputTokens: Int
    let cacheTokens: Int
    let inputLabel: String
    let outputLabel: String
    let cacheLabel: String

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    private var total: Int {
        max(inputTokens + outputTokens + cacheTokens, 0)
    }

    private var cacheColor: Color {
        colorScheme == .dark
            ? Color(red: 0xA7 / 255, green: 0x8B / 255, blue: 0xFA / 255)
            : Color(red: 0x6D / 255, green: 0x28 / 255, blue: 0xD9 / 255)
    }

    private var segments: [(id: String, count: Int, color: Color)] {
        [
            ("input", max(inputTokens, 0), palette.status(.goal)),
            ("output", max(outputTokens, 0), palette.status(.calm)),
            ("cache", max(cacheTokens, 0), cacheColor)
        ].filter { $0.count > 0 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
            GeometryReader { geometry in
                let width = geometry.size.width
                let activeSegments = segments
                let gapTotal = CGFloat(max(activeSegments.count - 1, 0)) * 2
                let usableWidth = max(width - gapTotal, 0)

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(palette.surface(.progressTrack))

                    if total > 0 && !activeSegments.isEmpty {
                        HStack(spacing: 2) {
                            ForEach(activeSegments, id: \.id) { segment in
                                let fraction = Double(segment.count) / Double(total)
                                RoundedRectangle(cornerRadius: 2.5, style: .continuous)
                                    .fill(segment.color)
                                    .frame(width: max(usableWidth * fraction, 4))
                            }
                        }
                    }
                }
            }
            .frame(height: 6)

            HStack(spacing: TokenPilotDesign.Spacing.md) {
                legendItem(label: inputLabel, count: inputTokens, color: palette.status(.goal))
                legendItem(label: outputLabel, count: outputTokens, color: palette.status(.calm))
                legendItem(label: cacheLabel, count: cacheTokens, color: cacheColor)
                Spacer(minLength: 0)
            }
        }
    }

    private func legendItem(label: String, count: Int, color: Color) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
                .accessibilityHidden(true)

            Text(label)
                .font(TokenPilotDesign.Typography.micro)
                .foregroundStyle(palette.text(.tertiary))
                .lineLimit(1)

            Text(TokenPilotFormatters.compactNumber(count))
                .font(TokenPilotDesign.Typography.metricSmall)
                .monospacedDigit()
                .foregroundStyle(palette.text(.secondary))
                .lineLimit(1)
        }
    }
}

/// High-contrast adaptive pill action button safe for nested Liquid Glass cards on macOS 26+.
struct CockpitActionButton: View {
    let title: String
    var systemImage: String? = nil
    var tint: Color? = nil
    var isProminent: Bool = false
    let action: () -> Void

    @State private var isHovered = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        let effectiveTint = tint ?? palette.status(.goal)
        Button(action: action) {
            HStack(spacing: 5) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(TokenPilotDesign.Typography.captionStrong)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(TokenPilotDesign.Typography.captionStrong)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, TokenPilotDesign.Spacing.md)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous)
                    .fill(backgroundColor(tint: effectiveTint))
            )
            .overlay(
                RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous)
                    .stroke(borderColor(tint: effectiveTint), lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
        .focusable()
        .onHover { hovering in
            isHovered = hovering
        }
    }

    private var foregroundColor: Color {
        if isProminent {
            return colorScheme == .dark ? palette.text(.primary) : Color.white
        }
        return palette.text(.primary)
    }

    private func backgroundColor(tint: Color) -> Color {
        if isProminent {
            if colorScheme == .dark {
                return tint.opacity(isHovered ? 0.32 : 0.24)
            }
            return isHovered ? tint.opacity(0.9) : tint
        }
        return isHovered ? palette.surface(.cardElevated) : palette.surface(.chip)
    }

    private func borderColor(tint: Color) -> Color {
        if isProminent {
            return tint.opacity(0.85)
        }
        return palette.borderColor(emphasized: isHovered)
    }
}
