import SwiftUI
import TokenCore

// MARK: - Precision Cockpit Arc Gauge

/// Calibrated 240-degree dual-ring cockpit dial with illuminated 25-tick bezel, recessed dial face, and glowing tip jewel.
struct CockpitArcGauge: View {
    let percent: Int
    let color: Color
    var accentColor: Color? = nil
    var size: CGFloat = 96
    var lineWidth: CGFloat = 7.5
    var centerLabel: String? = nil

    @Environment(\.colorScheme) private var colorScheme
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
        let ringInset = lineWidth / 2 + 7
        let ringDiameter = max(size - ringInset * 2, 22)
        let innerDialDiameter = max(ringDiameter - lineWidth - 4, 14)
        let tipAngle = Angle.degrees(150.0 + 240.0 * clampedFraction).radians
        let tipRadius = ringDiameter / 2

        ZStack {
            Canvas { context, canvasSize in
                let center = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                let outerRadius = min(canvasSize.width, canvasSize.height) / 2 - 1
                let innerRadius = outerRadius - 4.2

                let tickCount = 25
                for index in 0..<tickCount {
                    let progress = Double(index) / Double(tickCount - 1)
                    let angleDegrees = 150.0 + progress * 240.0
                    let angle = Angle.degrees(angleDegrees).radians
                    let isMajor = index % 4 == 0
                    let isLit = clampedFraction > 0 && progress <= clampedFraction + 0.001
                    let tickLengthOffset: CGFloat = isMajor ? 0 : 1.0
                    let start = CGPoint(
                        x: center.x + cos(angle) * (innerRadius + tickLengthOffset),
                        y: center.y + sin(angle) * (innerRadius + tickLengthOffset)
                    )
                    let end = CGPoint(
                        x: center.x + cos(angle) * outerRadius,
                        y: center.y + sin(angle) * outerRadius
                    )
                    var tickPath = Path()
                    tickPath.move(to: start)
                    tickPath.addLine(to: end)

                    let tickColor: Color
                    if isLit {
                        tickColor = color.opacity(isMajor ? 0.95 : 0.72)
                    } else {
                        tickColor = isMajor ? palette.text(.tertiary) : palette.borderColor()
                    }
                    context.stroke(
                        tickPath,
                        with: .color(tickColor),
                        lineWidth: isMajor ? 1.4 : 0.8
                    )
                }
            }

            Circle()
                .fill(
                    colorScheme == .dark
                        ? Color.black.opacity(0.28)
                        : Color.white.opacity(0.68)
                )
                .overlay(
                    Circle()
                        .stroke(
                            colorScheme == .dark
                                ? Color.white.opacity(0.08)
                                : palette.borderColor().opacity(0.45),
                            lineWidth: 0.75
                        )
                )
                .frame(width: innerDialDiameter, height: innerDialDiameter)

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
                    LinearGradient(
                        colors: [color.opacity(0.75), color],
                        startPoint: .bottomLeading,
                        endPoint: .topTrailing
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .frame(width: ringDiameter, height: ringDiameter)
                .rotationEffect(.degrees(150))
                .shadow(color: reduceTransparency ? .clear : color.opacity(colorScheme == .dark ? 0.52 : 0.24), radius: 7)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.35), value: clampedFraction)

            if clampedFraction > 0.02 {
                Circle()
                    .fill(Color.white.opacity(colorScheme == .dark ? 0.95 : 0.98))
                    .overlay(Circle().stroke(color, lineWidth: 1.5))
                    .frame(width: lineWidth - 1.5, height: lineWidth - 1.5)
                    .offset(
                        x: CGFloat(cos(tipAngle)) * tipRadius,
                        y: CGFloat(sin(tipAngle)) * tipRadius
                    )
                    .shadow(color: reduceTransparency ? .clear : color.opacity(0.55), radius: 4)
            }

            VStack(spacing: 4) {
                if let centerLabel, !centerLabel.isEmpty {
                    Text(centerLabel)
                        .font(TokenPilotDesign.Typography.cockpitTag)
                        .monospacedDigit()
                        .foregroundStyle(palette.text(.secondary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
                if let accentColor {
                    Capsule()
                        .fill(accentColor)
                        .frame(width: 14, height: 3)
                        .shadow(color: reduceTransparency ? .clear : accentColor.opacity(colorScheme == .dark ? 0.55 : 0.22), radius: 3)
                }
            }
            .frame(maxWidth: innerDialDiameter - 8)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Precision Segmented Bar

/// Telemetry bar with luminous gradient fill, top sheen, subtle 25%/50%/75% calibration ticks, and VoiceOver support.
struct CockpitSegmentedBar: View {
    let percent: Int
    let color: Color
    var height: CGFloat = 7
    var showThresholdTicks: Bool = true
    let accessibilityLabel: String
    let accessibilityValue: String

    @Environment(\.colorScheme) private var colorScheme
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

    private var clampedFraction: CGFloat {
        CGFloat(min(max(percent, 0), 100)) / 100.0
    }

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let fillWidth = max(width * clampedFraction, clampedFraction > 0 ? height : 0)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(palette.surface(.progressTrack))

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [color.opacity(0.78), color],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .overlay(
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(colorScheme == .dark ? 0.28 : 0.45),
                                        Color.clear
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    )
                    .frame(width: fillWidth)
                    .shadow(
                        color: reduceTransparency || clampedFraction <= 0
                            ? .clear
                            : color.opacity(colorScheme == .dark ? 0.34 : 0.14),
                        radius: 4
                    )
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.25), value: clampedFraction)

                if showThresholdTicks, width > 40 {
                    ForEach([0.25, 0.50, 0.75], id: \.self) { marker in
                        Rectangle()
                            .fill(palette.surface(.card).opacity(0.72))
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

/// Compact 2- or 3-column instrument readout strip inside hero cards.
/// Defaults to `frameless: true` (sculpted recessed micro-HUD wells).
struct CockpitTelemetryStrip: View {
    let cells: [CockpitTelemetryCell]
    var frameless: Bool = true
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        if !cells.isEmpty {
            if frameless {
                HStack(spacing: 6) {
                    ForEach(cells) { cell in
                        cellContent(cell)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(
                                        colorScheme == .dark
                                            ? Color.white.opacity(0.038)
                                            : Color(red: 0.08, green: 0.14, blue: 0.28).opacity(0.035)
                                    )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(
                                        colorScheme == .dark
                                            ? Color.white.opacity(0.075)
                                            : palette.borderColor().opacity(0.6),
                                        lineWidth: 0.75
                                    )
                            )
                    }
                }
            } else {
                HStack(spacing: 0) {
                    ForEach(Array(cells.enumerated()), id: \.element.id) { index, cell in
                        if index > 0 {
                            Rectangle()
                                .fill(palette.separatorColor)
                                .frame(width: 0.8)
                                .padding(.vertical, TokenPilotDesign.Spacing.xs)
                        }
                        cellContent(cell)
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

    private func cellContent(_ cell: CockpitTelemetryCell) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(cell.label)
                .font(TokenPilotDesign.Typography.micro)
                .foregroundStyle(palette.text(.tertiary))
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(cell.value)
                .font(TokenPilotDesign.Typography.metricCompact)
                .monospacedDigit()
                .contentTransition(.numericText())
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
    }
}

// MARK: - Cockpit Freshness Pill

/// Compact header status pill showing current telemetry mode (`LIVE`, `STALE`, `MOCK`, etc.).
struct CockpitFreshnessPill: View {
    let label: String
    let role: TokenPilotDesign.StatusRole
    var isLive: Bool = false

    @State private var pulseActive = false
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
                        .fill(dotColor.opacity(pulseActive ? 0.36 : 0.14))
                        .frame(width: 10, height: 10)
                        .scaleEffect(pulseActive ? 1.25 : 0.9)
                }
                Circle()
                    .fill(dotColor)
                    .frame(width: 5.5, height: 5.5)
            }
            .accessibilityHidden(true)
            .onAppear {
                guard isLive && !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
                    pulseActive = true
                }
            }

            Text(label)
                .font(TokenPilotDesign.Typography.cockpitTag)
                .foregroundStyle(palette.text(.secondary))
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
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

// MARK: - Cockpit Full-Width Capsule Tab Bar

struct CockpitTabItem<Selection: Hashable>: Identifiable {
    let selection: Selection
    let title: String
    let systemImage: String

    var id: Selection { selection }
}

/// Full-width capsule cockpit tab switcher for macOS Tahoe Liquid Glass hierarchy.
struct CockpitSegmentedTabBar<Selection: Hashable>: View {
    @Binding var selection: Selection
    let items: [CockpitTabItem<Selection>]

    @Namespace private var activeTabNamespace
    @State private var hoveredSelection: Selection?
    @Environment(\.colorScheme) private var colorScheme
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
                            .foregroundStyle(isSelected ? palette.status(.goal) : (isHovered ? palette.text(.primary) : palette.text(.secondary)))
                            .shadow(color: isSelected && colorScheme == .dark ? palette.status(.goal).opacity(0.45) : .clear, radius: 4)
                            .accessibilityHidden(true)

                        Text(item.title)
                            .font(TokenPilotDesign.Typography.label.weight(isSelected ? .semibold : .medium))
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 29)
                    .foregroundStyle(isSelected || isHovered ? palette.text(.primary) : palette.text(.secondary))
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(
                                    colorScheme == .dark
                                        ? Color.white.opacity(0.11)
                                        : Color.white.opacity(0.95)
                                )
                                .overlay(
                                    Capsule()
                                        .stroke(
                                            LinearGradient(
                                                colors: [
                                                    Color.white.opacity(colorScheme == .dark ? 0.24 : 0.85),
                                                    palette.borderColor(emphasized: true)
                                                ],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            ),
                                            lineWidth: palette.borderWidth()
                                        )
                                )
                                .shadow(
                                    color: Color.black.opacity(colorScheme == .dark ? 0.32 : 0.09),
                                    radius: 6,
                                    y: 2
                                )
                                .matchedGeometryEffect(id: "activeTabCapsule", in: activeTabNamespace)
                        } else if isHovered {
                            Capsule()
                                .fill(palette.surface(.chip).opacity(0.65))
                        }
                    }
                    .contentShape(Capsule())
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
            Capsule()
                .fill(
                    colorScheme == .dark
                        ? Color.black.opacity(0.32)
                        : Color(red: 0.08, green: 0.14, blue: 0.28).opacity(0.055)
                )
        )
        .overlay(
            Capsule()
                .stroke(
                    colorScheme == .dark
                        ? Color.white.opacity(0.08)
                        : palette.borderColor(),
                    lineWidth: palette.borderWidth()
                )
        )
    }
}

// MARK: - Cockpit Period Switcher & Filter Pills

/// Full-width capsule period/mode switcher wrapping caller-provided `CockpitPeriodButton` rows.
struct CockpitPeriodSwitcher<Selection: Hashable, Content: View>: View {
    @Binding var selection: Selection
    var spacing: CGFloat = 3
    var padding: CGFloat = 3
    @ViewBuilder let content: (Selection, @escaping (Selection) -> Void) -> Content

    @Environment(\.colorScheme) private var colorScheme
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
            Capsule()
                .fill(
                    colorScheme == .dark
                        ? Color.black.opacity(0.32)
                        : Color(red: 0.08, green: 0.14, blue: 0.28).opacity(0.055)
                )
        )
        .overlay(
            Capsule()
                .stroke(
                    colorScheme == .dark
                        ? Color.white.opacity(0.08)
                        : palette.borderColor(),
                    lineWidth: palette.borderWidth()
                )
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
    @Environment(\.colorScheme) private var colorScheme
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
                        Capsule()
                            .fill(
                                colorScheme == .dark
                                    ? Color.white.opacity(0.11)
                                    : Color.white.opacity(0.95)
                            )
                            .overlay(
                                Capsule()
                                    .stroke(
                                        LinearGradient(
                                            colors: [
                                                Color.white.opacity(colorScheme == .dark ? 0.22 : 0.85),
                                                palette.borderColor(emphasized: true)
                                            ],
                                            startPoint: .top,
                                            endPoint: .bottom
                                        ),
                                        lineWidth: palette.borderWidth()
                                    )
                            )
                            .shadow(
                                color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.08),
                                radius: 5,
                                y: 2
                            )
                    } else if isHovered {
                        Capsule()
                            .fill(palette.surface(.chip).opacity(0.65))
                    }
                }
                .contentShape(Capsule())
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

/// Proportional Input / Output / Cache segmented composition bar with monospaced percentage legend.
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
                                Capsule()
                                    .fill(segment.color)
                                    .frame(width: max(usableWidth * fraction, 5))
                            }
                        }
                    }
                }
            }
            .frame(height: 7)

            HStack(spacing: TokenPilotDesign.Spacing.md) {
                legendItem(label: inputLabel, count: inputTokens, color: palette.status(.goal))
                legendItem(label: outputLabel, count: outputTokens, color: palette.status(.calm))
                legendItem(label: cacheLabel, count: cacheTokens, color: cacheColor)
                Spacer(minLength: 0)
            }
        }
    }

    private func percentString(for count: Int) -> String {
        guard total > 0 else { return "" }
        let pct = Int((Double(max(count, 0)) / Double(total) * 100).rounded())
        return "(\(pct)%)"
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

            Text("\(TokenPilotFormatters.compactNumber(count)) \(percentString(for: count))")
                .font(TokenPilotDesign.Typography.metricSmall)
                .monospacedDigit()
                .foregroundStyle(palette.text(.secondary))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }
}

/// Reusable capsule button style safe for nested Liquid Glass cards on macOS 26+.
struct CockpitPillButtonStyle: ButtonStyle {
    var tint: Color? = nil
    var isProminent: Bool = false
    var isDestructive: Bool = false
    var isCompact: Bool = false

    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        let effectiveTint = isDestructive ? palette.status(.danger) : (tint ?? palette.status(.goal))
        configuration.label
            .font(isCompact ? TokenPilotDesign.Typography.micro : TokenPilotDesign.Typography.captionStrong)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
            .foregroundStyle(foregroundColor(tint: effectiveTint))
            .padding(.horizontal, isCompact ? TokenPilotDesign.Spacing.sm : TokenPilotDesign.Spacing.md)
            .padding(.vertical, isCompact ? 4 : 6)
            .background(
                Capsule()
                    .fill(backgroundColor(tint: effectiveTint, isPressed: configuration.isPressed))
            )
            .overlay(
                Capsule()
                    .stroke(borderColor(tint: effectiveTint), lineWidth: 1)
            )
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed && isEnabled ? 0.97 : 1)
            .opacity(isEnabled ? 1 : 0.48)
            .focusable()
            .onHover { hovering in
                isHovered = hovering
            }
    }

    private func foregroundColor(tint: Color) -> Color {
        if isDestructive {
            return palette.status(.danger)
        }
        if isProminent {
            return colorScheme == .dark ? palette.text(.primary) : Color.white
        }
        if self.tint != nil {
            return tint
        }
        return palette.text(.primary)
    }

    private func backgroundColor(tint: Color, isPressed: Bool) -> Color {
        let active = isHovered || isPressed
        if isDestructive {
            return palette.status(.danger).opacity(active ? 0.16 : 0.08)
        }
        if isProminent {
            if colorScheme == .dark {
                return tint.opacity(active ? 0.34 : 0.24)
            }
            return active ? tint.opacity(0.9) : tint
        }
        return active ? palette.surface(.cardElevated) : palette.surface(.chip)
    }

    private func borderColor(tint: Color) -> Color {
        if isDestructive {
            return palette.status(.danger).opacity(0.45)
        }
        if isProminent {
            return tint.opacity(0.85)
        }
        return palette.borderColor(emphasized: isHovered)
    }
}

/// High-contrast adaptive pill action button safe for nested Liquid Glass cards on macOS 26+.
struct CockpitActionButton: View {
    let title: String
    var systemImage: String? = nil
    var tint: Color? = nil
    var isProminent: Bool = false
    var isDestructive: Bool = false
    var isCompact: Bool = false
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: isCompact ? 4 : 5) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(isCompact ? TokenPilotDesign.Typography.micro : TokenPilotDesign.Typography.captionStrong)
                        .accessibilityHidden(true)
                }
                Text(title)
            }
        }
        .buttonStyle(
            CockpitPillButtonStyle(
                tint: tint,
                isProminent: isProminent,
                isDestructive: isDestructive,
                isCompact: isCompact
            )
        )
        .disabled(isDisabled)
    }
}
