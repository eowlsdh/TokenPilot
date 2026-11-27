import AppKit
import SwiftUI
import TokenCore

enum TokenPilotDesign {
    enum Surface: Equatable {
        case background
        case card
        case cardElevated
        case cardMuted
        case chip
        case badge
        case progressTrack
        case separator
    }

    enum TextRole {
        case primary
        case secondary
        case tertiary
    }

    enum StatusRole {
        case danger
        case warning
        case calm
        case goal
        case trust
        case neutral
    }
    struct SemanticPalette {
        let colorSchemeContrast: ColorSchemeContrast

        init(colorSchemeContrast: ColorSchemeContrast) {
            self.colorSchemeContrast = colorSchemeContrast
        }

        func surface(_ role: Surface) -> Color {
            TokenPilotDesign.surfaceColor(role, contrast: colorSchemeContrast)
        }

        func text(_ role: TextRole) -> Color {
            TokenPilotDesign.textColor(role, contrast: colorSchemeContrast)
        }

        func status(_ role: StatusRole) -> Color {
            TokenPilotDesign.statusColor(role, contrast: colorSchemeContrast)
        }

        func borderColor(emphasized: Bool = false) -> Color {
            TokenPilotDesign.borderColor(colorSchemeContrast, emphasized: emphasized)
        }

        func borderWidth(emphasized: Bool = false) -> CGFloat {
            TokenPilotDesign.borderWidth(colorSchemeContrast, emphasized: emphasized)
        }

        var separatorColor: Color {
            TokenPilotDesign.separatorColor(colorSchemeContrast)
        }

        var glassTint: Color {
            TokenPilotDesign.glassTintDefinition.color(contrast: colorSchemeContrast)
        }

        var glassHighlight: Color {
            TokenPilotDesign.glassHighlightDefinition.color(contrast: colorSchemeContrast)
        }

        func accent(for provider: Provider) -> Color {
            TokenPilotDesign.accent(for: provider, contrast: colorSchemeContrast)
        }

        func riskColor(_ percent: Int?) -> Color {
            TokenPilotDesign.riskColor(percent, contrast: colorSchemeContrast)
        }

        func quotaRiskColor(_ risk: CapacityRisk, eligibility: CapacityAlertEligibility) -> Color {
            TokenPilotDesign.quotaRiskColor(risk, eligibility: eligibility, contrast: colorSchemeContrast)
        }

        func confidenceColor(_ confidence: DataConfidence) -> Color {
            TokenPilotDesign.confidenceColor(confidence, contrast: colorSchemeContrast)
        }

        func freshnessColor(_ freshness: CapacityFreshness) -> Color {
            TokenPilotDesign.freshnessColor(freshness, contrast: colorSchemeContrast)
        }

        func freshnessColor(_ state: ProviderFreshnessState) -> Color {
            TokenPilotDesign.freshnessColor(state, contrast: colorSchemeContrast)
        }
    }

    private struct SemanticColorDefinition {
        let light: NSColor
        let dark: NSColor
        let lightHighContrast: NSColor?
        let darkHighContrast: NSColor?

        init(
            light: NSColor,
            dark: NSColor,
            lightHighContrast: NSColor? = nil,
            darkHighContrast: NSColor? = nil
        ) {
            self.light = light
            self.dark = dark
            self.lightHighContrast = lightHighContrast
            self.darkHighContrast = darkHighContrast
        }

        func color(contrast: ColorSchemeContrast? = nil) -> Color {
            TokenPilotDesign.semanticColor(
                light: light,
                dark: dark,
                lightHighContrast: lightHighContrast,
                darkHighContrast: darkHighContrast,
                contrast: contrast
            )
        }

        func nsColor(contrast: ColorSchemeContrast? = nil) -> NSColor {
            TokenPilotDesign.semanticNSColor(
                light: light,
                dark: dark,
                lightHighContrast: lightHighContrast,
                darkHighContrast: darkHighContrast,
                contrast: contrast
            )
        }
    }

    enum Typography {
        static let appTitle = Font.system(size: 16, weight: .semibold, design: .rounded)
        static let sectionTitle = Font.system(size: 13, weight: .bold, design: .rounded)
        static let cardTitle = Font.system(size: 14, weight: .semibold, design: .rounded)
        static let label = Font.system(size: 12, weight: .medium)
        static let caption = Font.system(size: 11, weight: .medium)
        /// Multi-line explanatory copy. Regular weight so a paragraph does not read as a label,
        /// and 11pt rather than the 10pt `.caption2` this replaced across Settings.
        static let explanation = Font.system(size: 11, weight: .regular)
        /// Metadata lines, chips and small labels. Proportional: these carry words ("방금 업데이트됨",
        /// "5 주의 필요"), and a monospaced face spread Hangul out like a typewriter. Call sites that
        /// line numbers up add `monospacedDigit()`.
        static let micro = Font.system(size: 10, weight: .semibold)
        static let metric = Font.system(size: 13, weight: .semibold, design: .monospaced)
        /// Metrics in a row that already carries a larger figure — provider rows, chart values.
        /// Eleven sites spelled these two out inline because the ramp stopped at `metric`, so the
        /// numbers in this app came in three sizes and only one of them was a token.
        static let metricCompact = Font.system(size: 12, weight: .semibold, design: .monospaced)
        static let metricSmall = Font.system(size: 11, weight: .semibold, design: .monospaced)
        /// Words that stand where a `metric` figure would ("Claude Code" as the most used provider):
        /// the metric's size and weight, in the proportional face.
        static let metricWord = Font.system(size: 13, weight: .semibold)
        /// `caption` weight for a label that has to win against the value beside it.
        static let captionStrong = Font.system(size: 11, weight: .semibold)
        /// Proportional with `monospacedDigit()` at the call site: at 38 pt a monospaced "." or "%"
        /// takes a full digit cell, and a balance read "$3 . 34". One figure has nothing to align.
        static let metricLarge = Font.system(size: 38, weight: .semibold)
        /// The word beside a `metricLarge` figure ("남음", "left", "残り"). Set at 38 pt with the number,
        /// "42% 남음" read as one shouted slab; the figure is the point, the word only qualifies it.
        static let metricLargeUnit = Font.system(size: 17, weight: .semibold, design: .rounded)
        static let cockpitHero = Font.system(size: 36, weight: .bold, design: .rounded)
        static let heroDisplay = Font.system(size: 44, weight: .bold, design: .rounded)
        static let heroStage = Font.system(size: 50, weight: .bold, design: .rounded)
        static let summaryHero = Font.system(size: 30, weight: .bold, design: .rounded)
        static let summaryStage = Font.system(size: 36, weight: .bold, design: .rounded)
        static let cockpitTag = Font.system(size: 9.5, weight: .bold, design: .monospaced)
        static let badge = Font.system(size: 11, weight: .semibold)
        /// Chart axis ticks and heatmap month labels. Was 7-8pt inline, which is below the floor
        /// for anything a reader is expected to actually read.
        static let axis = Font.system(size: 9, weight: .medium, design: .monospaced)
        /// Leading glyph inside a chip, sized to sit with `micro` text.
        static let chipGlyph = Font.system(size: 9, weight: .semibold)
        static let glyph = Font.system(size: 12, weight: .semibold)
    }

    enum Spacing {
        static let xxs: CGFloat = 3
        static let xs: CGFloat = 4
        static let sm: CGFloat = 6
        static let md: CGFloat = 9
        static let lg: CGFloat = 11
        static let xl: CGFloat = 14
        static let section: CGFloat = 12
    }

    enum Radius {
        /// Progress bars and other 2-4pt fills.
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 5
        static let sm: CGFloat = 8
        static let md: CGFloat = 10
        static let card: CGFloat = 16
        static let lg: CGFloat = 20
    }

    // Semantic, system-aware palette. Values are intentionally quiet; status is the only high-chroma layer.
    private static let backgroundDefinition = SemanticColorDefinition(
        light: rgb(0.965, 0.969, 0.980),
        dark: rgb(0.039, 0.039, 0.043),
        lightHighContrast: rgb(1.000, 1.000, 1.000),
        darkHighContrast: rgb(0.000, 0.000, 0.000)
    )
    static let background = backgroundDefinition.color()

    private static let cardDefinition = SemanticColorDefinition(
        light: rgb(1.000, 1.000, 1.000),
        dark: rgb(0.064, 0.067, 0.073),
        lightHighContrast: rgb(1.000, 1.000, 1.000),
        darkHighContrast: rgb(0.045, 0.047, 0.052)
    )
    static let card = cardDefinition.color()

    private static let cardElevatedDefinition = SemanticColorDefinition(
        light: rgb(0.988, 0.990, 1.000),
        dark: rgb(0.082, 0.086, 0.094),
        lightHighContrast: rgb(1.000, 1.000, 1.000),
        darkHighContrast: rgb(0.071, 0.075, 0.086)
    )
    static let cardElevated = cardElevatedDefinition.color()

    private static let cardMutedDefinition = SemanticColorDefinition(
        light: rgb(0.929, 0.937, 0.957),
        dark: rgb(0.102, 0.106, 0.118),
        lightHighContrast: rgb(0.902, 0.914, 0.945),
        darkHighContrast: rgb(0.125, 0.132, 0.149)
    )
    static let cardMuted = cardMutedDefinition.color()

    private static let borderDefinition = SemanticColorDefinition(
        light: rgb(0.800, 0.816, 0.855),
        dark: rgb(0.168, 0.176, 0.196),
        lightHighContrast: rgb(0.480, 0.512, 0.580),
        darkHighContrast: rgb(0.390, 0.415, 0.480)
    )
    static let border = borderDefinition.color()

    private static let borderStrongDefinition = SemanticColorDefinition(
        light: rgb(0.420, 0.455, 0.530),
        dark: rgb(0.480, 0.510, 0.590),
        lightHighContrast: rgb(0.245, 0.275, 0.345),
        darkHighContrast: rgb(0.620, 0.650, 0.730)
    )
    static let borderStrong = borderStrongDefinition.color()

    private static let borderMutedDefinition = SemanticColorDefinition(
        light: rgb(0.836, 0.850, 0.884),
        dark: rgb(0.145, 0.153, 0.173),
        lightHighContrast: rgb(0.480, 0.512, 0.580),
        darkHighContrast: rgb(0.390, 0.415, 0.480)
    )
    static let borderMuted = borderMutedDefinition.color()

    private static let borderElevatedDefinition = SemanticColorDefinition(
        light: rgb(0.590, 0.620, 0.680),
        dark: rgb(0.360, 0.385, 0.450),
        lightHighContrast: rgb(0.245, 0.275, 0.345),
        darkHighContrast: rgb(0.620, 0.650, 0.730)
    )
    static let borderElevated = borderElevatedDefinition.color()

    private static let separatorLineDefinition = SemanticColorDefinition(
        light: rgb(0.850, 0.862, 0.892),
        dark: rgb(0.132, 0.140, 0.158),
        lightHighContrast: rgb(0.420, 0.455, 0.530),
        darkHighContrast: rgb(0.560, 0.590, 0.670)
    )
    static let separatorLine = separatorLineDefinition.color()

    // Subtle surface layers.
    private static let glassTintDefinition = SemanticColorDefinition(
        light: rgb(1.000, 1.000, 1.000, alpha: 0.34),
        dark: rgb(0.000, 0.000, 0.000, alpha: 0.16),
        lightHighContrast: rgb(1.000, 1.000, 1.000, alpha: 0.42),
        darkHighContrast: rgb(0.000, 0.000, 0.000, alpha: 0.26)
    )
    static let glassTint = glassTintDefinition.color()

    private static let glassHighlightDefinition = SemanticColorDefinition(
        light: rgb(1.000, 1.000, 1.000, alpha: 0.72),
        dark: rgb(1.000, 1.000, 1.000, alpha: 0.07),
        lightHighContrast: rgb(1.000, 1.000, 1.000, alpha: 0.90),
        darkHighContrast: rgb(1.000, 1.000, 1.000, alpha: 0.12)
    )
    static let glassHighlight = glassHighlightDefinition.color()

    private static let neutralChipDefinition = SemanticColorDefinition(
        light: rgb(0.918, 0.926, 0.947),
        dark: rgb(0.125, 0.132, 0.150),
        lightHighContrast: rgb(0.870, 0.888, 0.925),
        darkHighContrast: rgb(0.175, 0.188, 0.220)
    )
    static let neutralChip = neutralChipDefinition.color()

    private static let progressTrackDefinition = SemanticColorDefinition(
        light: rgb(0.872, 0.886, 0.918),
        dark: rgb(0.145, 0.152, 0.172),
        lightHighContrast: rgb(0.805, 0.830, 0.885),
        darkHighContrast: rgb(0.210, 0.225, 0.260)
    )
    static let progressTrack = progressTrackDefinition.color()

    private static let textPrimaryDefinition = SemanticColorDefinition(
        light: rgb(0.110, 0.112, 0.125),
        dark: rgb(0.957, 0.957, 0.961),
        lightHighContrast: rgb(0.000, 0.000, 0.000),
        darkHighContrast: rgb(1.000, 1.000, 1.000)
    )
    static let textPrimary = textPrimaryDefinition.color()

    private static let textSecondaryDefinition = SemanticColorDefinition(
        light: rgb(0.365, 0.385, 0.430),
        dark: rgb(0.663, 0.663, 0.698),
        lightHighContrast: rgb(0.195, 0.215, 0.260),
        darkHighContrast: rgb(0.830, 0.835, 0.870)
    )
    static let textSecondary = textSecondaryDefinition.color()

    // Tertiary carries 10-11pt labels, so it is held to the 4.5:1 small-text bar on
    // every surface it lands on. The previous values measured 3.47:1 (light, card),
    // 3.01:1 (light, muted card) and 4.44:1 (dark, card); these clear 4.5:1 against
    // card, background, and muted card in both appearances.
    private static let textTertiaryDefinition = SemanticColorDefinition(
        light: rgb(0.408, 0.424, 0.464),
        dark: rgb(0.526, 0.526, 0.570),
        lightHighContrast: rgb(0.305, 0.330, 0.390),
        darkHighContrast: rgb(0.690, 0.700, 0.750)
    )
    static let textTertiary = textTertiaryDefinition.color()

    private static let dangerDefinition = SemanticColorDefinition(
        light: rgb(0.740, 0.045, 0.050),
        dark: rgb(1.000, 0.271, 0.227),
        lightHighContrast: rgb(0.540, 0.000, 0.000),
        darkHighContrast: rgb(1.000, 0.410, 0.360)
    )
    static let danger = dangerDefinition.color()

    // Light-mode warning sits on muted cards too, where the old value measured 4.16:1.
    private static let warningDefinition = SemanticColorDefinition(
        light: rgb(0.660, 0.330, 0.000),
        dark: rgb(0.961, 0.647, 0.141),
        lightHighContrast: rgb(0.500, 0.245, 0.000),
        darkHighContrast: rgb(1.000, 0.780, 0.250)
    )
    static let warning = warningDefinition.color()

    private static let calmDefinition = SemanticColorDefinition(
        light: rgb(0.000, 0.475, 0.180),
        dark: rgb(0.188, 0.820, 0.345),
        lightHighContrast: rgb(0.000, 0.350, 0.125),
        darkHighContrast: rgb(0.315, 0.930, 0.455)
    )
    static let calm = calmDefinition.color()

    private static let goalDefinition = SemanticColorDefinition(
        light: rgb(0.000, 0.390, 0.760),
        dark: rgb(0.361, 0.722, 1.000),
        lightHighContrast: rgb(0.000, 0.265, 0.610),
        darkHighContrast: rgb(0.550, 0.820, 1.000)
    )
    static let goal = goalDefinition.color()

    private static let trustDefinition = SemanticColorDefinition(
        light: rgb(0.345, 0.370, 0.435),
        dark: rgb(0.690, 0.706, 0.753),
        lightHighContrast: rgb(0.215, 0.240, 0.300),
        darkHighContrast: rgb(0.825, 0.840, 0.890)
    )
    static let trust = trustDefinition.color()

    static let cardRadius = Radius.card
    static let cardPadding = Spacing.xl
    /// Denser cards (charts, list cards) still share one rhythm instead of the 10/12/14 mix that
    /// made neighbouring cards look mismatched.
    static let cardPaddingCompact = Spacing.section
    static let rowSpacing = Spacing.md
    static let sectionSpacing = Spacing.section

    /// The popover's fixed size, in one place.
    ///
    /// It was written out at four call sites — the `NSPopover` content size, both hosting-controller
    /// frames, and the root view's own frame. Four copies of a window size is three chances for the
    /// popover and the view inside it to disagree about how big they are.
    static let popoverWidth: CGFloat = 420
    static let popoverHeight: CGFloat = 620

    static func surface(_ role: Surface) -> Color {
        surfaceColor(role, contrast: nil)
    }

    private static func surfaceColor(_ role: Surface, contrast: ColorSchemeContrast?) -> Color {
        switch role {
        case .background: return backgroundDefinition.color(contrast: contrast)
        case .card: return cardDefinition.color(contrast: contrast)
        case .cardElevated: return cardElevatedDefinition.color(contrast: contrast)
        case .cardMuted: return cardMutedDefinition.color(contrast: contrast)
        case .chip: return neutralChipDefinition.color(contrast: contrast)
        case .badge: return neutralChipDefinition.color(contrast: contrast)
        case .progressTrack: return progressTrackDefinition.color(contrast: contrast)
        case .separator: return separatorLineDefinition.color(contrast: contrast)
        }
    }

    static func text(_ role: TextRole) -> Color {
        textColor(role, contrast: nil)
    }

    private static func textColor(_ role: TextRole, contrast: ColorSchemeContrast?) -> Color {
        switch role {
        case .primary: return textPrimaryDefinition.color(contrast: contrast)
        case .secondary: return textSecondaryDefinition.color(contrast: contrast)
        case .tertiary: return textTertiaryDefinition.color(contrast: contrast)
        }
    }

    static func status(_ role: StatusRole) -> Color {
        statusColor(role, contrast: nil)
    }

    private static func statusColor(_ role: StatusRole, contrast: ColorSchemeContrast?) -> Color {
        switch role {
        case .danger: return dangerDefinition.color(contrast: contrast)
        case .warning: return warningDefinition.color(contrast: contrast)
        case .calm: return calmDefinition.color(contrast: contrast)
        case .goal: return goalDefinition.color(contrast: contrast)
        case .trust: return trustDefinition.color(contrast: contrast)
        case .neutral: return textSecondaryDefinition.color(contrast: contrast)
        }
    }

    static func borderColor(_ contrast: ColorSchemeContrast, emphasized: Bool = false) -> Color {
        if contrast == .increased {
            return emphasized ? borderStrongDefinition.color(contrast: contrast) : borderDefinition.color(contrast: contrast)
        }
        return emphasized ? borderElevatedDefinition.color(contrast: contrast) : borderMutedDefinition.color(contrast: contrast)
    }

    static func borderWidth(_ contrast: ColorSchemeContrast, emphasized: Bool = false) -> CGFloat {
        if contrast == .increased {
            return emphasized ? 1.4 : 1.15
        }
        return emphasized ? 1.0 : 0.8
    }

    static func separatorColor(_ contrast: ColorSchemeContrast) -> Color {
        contrast == .increased ? borderStrongDefinition.color(contrast: contrast) : separatorLineDefinition.color(contrast: contrast)
    }

    static func accent(for provider: Provider) -> Color {
        accent(for: provider, contrast: nil)
    }

    private static func accent(for provider: Provider, contrast: ColorSchemeContrast?) -> Color {
        switch provider {
        case .claude:
            return SemanticColorDefinition(
                light: rgb(0.700, 0.300, 0.010),
                dark: rgb(1.000, 0.640, 0.230),
                lightHighContrast: rgb(0.590, 0.235, 0.000),
                darkHighContrast: rgb(1.000, 0.720, 0.330)
            )
            .color(contrast: contrast)
        case .codex:
            return SemanticColorDefinition(
                light: rgb(0.000, 0.480, 0.210),
                dark: rgb(0.160, 0.740, 0.370),
                lightHighContrast: rgb(0.000, 0.380, 0.155),
                darkHighContrast: rgb(0.310, 0.880, 0.480)
            )
            .color(contrast: contrast)
        case .gemini:
            return SemanticColorDefinition(
                light: rgb(0.285, 0.285, 0.780),
                dark: rgb(0.480, 0.480, 0.950),
                lightHighContrast: rgb(0.170, 0.170, 0.640),
                darkHighContrast: rgb(0.650, 0.650, 1.000)
            )
            .color(contrast: contrast)
        case .deepseek:
            return SemanticColorDefinition(
                light: rgb(0.000, 0.455, 0.760),
                dark: rgb(0.250, 0.760, 1.000),
                lightHighContrast: rgb(0.000, 0.315, 0.620),
                darkHighContrast: rgb(0.440, 0.850, 1.000)
            )
            .color(contrast: contrast)
        case .xai:
            return SemanticColorDefinition(
                light: rgb(0.410, 0.185, 0.760),
                dark: rgb(0.690, 0.520, 1.000),
                lightHighContrast: rgb(0.285, 0.095, 0.640),
                darkHighContrast: rgb(0.790, 0.660, 1.000)
            )
            .color(contrast: contrast)
        case .opencode:
            return SemanticColorDefinition(
                light: rgb(0.180, 0.235, 0.320),
                dark: rgb(0.620, 0.690, 0.780),
                lightHighContrast: rgb(0.090, 0.140, 0.210),
                darkHighContrast: rgb(0.760, 0.820, 0.900)
            )
            .color(contrast: contrast)
        case .kiro:
            return SemanticColorDefinition(
                light: rgb(0.500, 0.180, 0.900),
                dark: rgb(0.720, 0.470, 1.000),
                lightHighContrast: rgb(0.370, 0.080, 0.760),
                darkHighContrast: rgb(0.830, 0.630, 1.000)
            )
            .color(contrast: contrast)
        case .commandcode:
            // Rose-plum: the one hue band no other provider uses, and it clears 4.5:1 on
            // card and muted card in light appearance as well as on the dark card.
            return SemanticColorDefinition(
                light: rgb(0.700, 0.100, 0.450),
                dark: rgb(1.000, 0.420, 0.720),
                lightHighContrast: rgb(0.520, 0.040, 0.360),
                darkHighContrast: rgb(1.000, 0.560, 0.800)
            )
            .color(contrast: contrast)
        case .jetbrains:
            return SemanticColorDefinition(
                light: rgb(0.740, 0.260, 0.080),
                dark: rgb(1.000, 0.520, 0.260),
                lightHighContrast: rgb(0.670, 0.200, 0.050),
                darkHighContrast: rgb(1.000, 0.620, 0.360)
            )
            .color(contrast: contrast)
        case .minimax:
            return SemanticColorDefinition(
                light: rgb(0.000, 0.470, 0.510),
                dark: rgb(0.160, 0.760, 0.800),
                lightHighContrast: rgb(0.000, 0.420, 0.460),
                darkHighContrast: rgb(0.330, 0.850, 0.880)
            )
            .color(contrast: contrast)
        case .zai:
            return SemanticColorDefinition(
                light: rgb(0.230, 0.400, 0.780),
                dark: rgb(0.420, 0.620, 1.000),
                lightHighContrast: rgb(0.120, 0.270, 0.620),
                darkHighContrast: rgb(0.570, 0.730, 1.000)
            )
            .color(contrast: contrast)
        case .openrouter:
            return SemanticColorDefinition(
                light: rgb(0.620, 0.220, 0.220),
                dark: rgb(0.900, 0.380, 0.360),
                lightHighContrast: rgb(0.480, 0.110, 0.110),
                darkHighContrast: rgb(0.960, 0.520, 0.470)
            )
            .color(contrast: contrast)
        }
    }

    static func riskColor(_ percent: Int?) -> Color {
        riskColor(percent, contrast: nil)
    }

    /// How much, on a 0...1 scale — deliberately not the risk palette.
    ///
    /// The activity charts used `danger`/`warning` for their top two bands, so the busiest hour of
    /// a perfectly normal day rendered in the same red as a critical quota sitting two cards above
    /// it. Volume gets its own quiet ramp; red stays reserved for something being wrong. Matches
    /// the heatmap, which was already doing this.
    static func activityIntensity(_ ratio: Double) -> Color {
        switch ratio {
        case ..<0.001: return surface(.separator).opacity(0.5)
        case ..<0.25: return trust.opacity(0.30)
        case ..<0.50: return trust.opacity(0.50)
        case ..<0.75: return trust.opacity(0.72)
        default: return calm.opacity(0.85)
        }
    }

    private static func riskColor(_ percent: Int?, contrast: ColorSchemeContrast?) -> Color {
        guard let percent else { return textSecondaryDefinition.color(contrast: contrast) }
        switch CapacityRisk.forUsedPercent(percent) {
        case .critical: return dangerDefinition.color(contrast: contrast)
        case .warning: return warningDefinition.color(contrast: contrast)
        default: return calmDefinition.color(contrast: contrast)
        }
    }

    /// Risk color for AppKit drawing, from the same definitions and thresholds the
    /// popover uses, so one window never reads amber in the menu bar and calm inside.
    static func riskNSColor(_ risk: CapacityRisk) -> NSColor {
        switch risk {
        case .critical: return dangerDefinition.nsColor()
        case .warning: return warningDefinition.nsColor()
        case .normal: return calmDefinition.nsColor()
        case .informational, .stale, .unavailable: return textSecondaryDefinition.nsColor()
        }
    }

    static func quotaRiskColor(_ risk: CapacityRisk, eligibility: CapacityAlertEligibility) -> Color {
        quotaRiskColor(risk, eligibility: eligibility, contrast: nil)
    }

    private static func quotaRiskColor(
        _ risk: CapacityRisk,
        eligibility: CapacityAlertEligibility,
        contrast: ColorSchemeContrast?
    ) -> Color {
        switch eligibility {
        case .percent:
            switch risk {
            case .critical: return dangerDefinition.color(contrast: contrast)
            case .warning: return warningDefinition.color(contrast: contrast)
            case .normal: return calmDefinition.color(contrast: contrast)
            case .informational: return textSecondaryDefinition.color(contrast: contrast)
            case .stale: return warningDefinition.color(contrast: contrast)
            case .unavailable: return textTertiaryDefinition.color(contrast: contrast)
            }
        case .balance, .ineligible:
            switch risk {
            case .critical, .warning, .stale:
                return warningDefinition.color(contrast: contrast)
            case .normal, .informational:
                return textSecondaryDefinition.color(contrast: contrast)
            case .unavailable:
                return textTertiaryDefinition.color(contrast: contrast)
            }
        }
    }

    static func confidenceColor(_ confidence: DataConfidence) -> Color {
        confidenceColor(confidence, contrast: nil)
    }

    private static func confidenceColor(_ confidence: DataConfidence, contrast: ColorSchemeContrast?) -> Color {
        switch confidence {
        case .high: return trustDefinition.color(contrast: contrast)
        case .medium: return textSecondaryDefinition.color(contrast: contrast)
        case .low, .manual: return textSecondaryDefinition.color(contrast: contrast)
        }
    }

    static func freshnessColor(_ freshness: CapacityFreshness) -> Color {
        freshnessColor(freshness, contrast: nil)
    }

    private static func freshnessColor(_ freshness: CapacityFreshness, contrast: ColorSchemeContrast?) -> Color {
        switch freshness {
        case .fresh: return trustDefinition.color(contrast: contrast)
        case .stale: return textSecondaryDefinition.color(contrast: contrast)
        case .unavailable: return textTertiaryDefinition.color(contrast: contrast)
        }
    }

    static func freshnessColor(_ state: ProviderFreshnessState, contrast: ColorSchemeContrast? = nil) -> Color {
        switch state {
        case .live: return calmDefinition.color(contrast: contrast)
        case .idleValid: return trustDefinition.color(contrast: contrast)
        case .stale: return warningDefinition.color(contrast: contrast)
        case .disconnected: return textTertiaryDefinition.color(contrast: contrast)
        }
    }
    private static func semanticColor(
        light: NSColor,
        dark: NSColor,
        lightHighContrast: NSColor? = nil,
        darkHighContrast: NSColor? = nil,
        contrast: ColorSchemeContrast? = nil
    ) -> Color {
        Color(
            semanticNSColor(
                light: light,
                dark: dark,
                lightHighContrast: lightHighContrast,
                darkHighContrast: darkHighContrast,
                contrast: contrast
            )
        )
    }

    /// The same dynamic color as `semanticColor`, for AppKit surfaces (the menu bar
    /// draws with `NSColor`, and drawing it with `.systemRed`/`.systemOrange` was how
    /// the menu bar ended up ignoring the high-contrast variants).
    private static func semanticNSColor(
        light: NSColor,
        dark: NSColor,
        lightHighContrast: NSColor? = nil,
        darkHighContrast: NSColor? = nil,
        contrast: ColorSchemeContrast? = nil
    ) -> NSColor {
        NSColor(name: nil) { appearance in
            let match = appearance.bestMatch(from: [
                .accessibilityHighContrastDarkAqua,
                .darkAqua,
                .accessibilityHighContrastAqua,
                .aqua
            ])
            let nativeHighContrast: Bool
            switch match {
            case .accessibilityHighContrastDarkAqua, .accessibilityHighContrastAqua:
                nativeHighContrast = true
            default:
                nativeHighContrast = false
            }
            let useHighContrast = contrast.map { $0 == .increased } ?? nativeHighContrast

            switch match {
            case .accessibilityHighContrastDarkAqua, .darkAqua:
                return useHighContrast ? (darkHighContrast ?? dark) : dark
            default:
                return useHighContrast ? (lightHighContrast ?? light) : light
            }
        }
    }

    private static func rgb(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, alpha: CGFloat = 1.0) -> NSColor {
        NSColor(srgbRed: red, green: green, blue: blue, alpha: alpha)
    }
}

func localized(_ key: String, language: TokenPilotLanguage) -> String {
    TokenPilotLocalizer.localized(key, language: language)
}

struct TokenPilotLanguageEnvironmentKey: EnvironmentKey {
    static let defaultValue: TokenPilotLanguage = .system
}
struct TokenPilotPercentDisplayKey: EnvironmentKey {
    static let defaultValue: CapacityPercentDisplay = .remaining
}
private struct TokenPilotReduceMotionOverrideKey: EnvironmentKey {
    static let defaultValue: Bool? = nil
}

private struct TokenPilotReduceTransparencyOverrideKey: EnvironmentKey {
    static let defaultValue: Bool? = nil
}

private struct TokenPilotContrastOverrideKey: EnvironmentKey {
    static let defaultValue: ColorSchemeContrast? = nil
}
private struct TokenPilotDifferentiateWithoutColorKey: EnvironmentKey {
    static let defaultValue: Bool = false
}
private struct TokenPilotSemanticPaletteKey: EnvironmentKey {
    static let defaultValue = TokenPilotDesign.SemanticPalette(colorSchemeContrast: .standard)
}



extension EnvironmentValues {
    /// Whether limits read as remaining or used — `AppSettings.capacityPercentDisplay`.
    var tokenPilotPercentDisplay: CapacityPercentDisplay {
        get { self[TokenPilotPercentDisplayKey.self] }
        set { self[TokenPilotPercentDisplayKey.self] = newValue }
    }

    var tokenPilotLanguage: TokenPilotLanguage {
        get { self[TokenPilotLanguageEnvironmentKey.self] }
        set { self[TokenPilotLanguageEnvironmentKey.self] = newValue }
    }

    var tokenPilotReduceMotionOverride: Bool? {
        get { self[TokenPilotReduceMotionOverrideKey.self] }
        set { self[TokenPilotReduceMotionOverrideKey.self] = newValue }
    }

    var tokenPilotReduceTransparencyOverride: Bool? {
        get { self[TokenPilotReduceTransparencyOverrideKey.self] }
        set { self[TokenPilotReduceTransparencyOverrideKey.self] = newValue }
    }

    var tokenPilotContrastOverride: ColorSchemeContrast? {
        get { self[TokenPilotContrastOverrideKey.self] }
        set { self[TokenPilotContrastOverrideKey.self] = newValue }
    }

    var tokenPilotDifferentiateWithoutColor: Bool {
        get { self[TokenPilotDifferentiateWithoutColorKey.self] }
        set { self[TokenPilotDifferentiateWithoutColorKey.self] = newValue }
    }

    var tokenPilotSemanticPalette: TokenPilotDesign.SemanticPalette {
        get { self[TokenPilotSemanticPaletteKey.self] }
        set { self[TokenPilotSemanticPaletteKey.self] = newValue }
    }
}

private struct TokenPilotSemanticPaletteModifier: ViewModifier {
    @Environment(\.colorSchemeContrast) private var systemColorSchemeContrast
    @Environment(\.accessibilityDifferentiateWithoutColor) private var systemDifferentiateWithoutColor
    @Environment(\.tokenPilotContrastOverride) private var contrastOverride

    func body(content: Content) -> some View {
        content
            .environment(
                \.tokenPilotSemanticPalette,
                TokenPilotDesign.SemanticPalette(colorSchemeContrast: contrastOverride ?? systemColorSchemeContrast)
            )
            .environment(\.tokenPilotDifferentiateWithoutColor, systemDifferentiateWithoutColor)
    }
}

extension View {
    func tokenPilotSemanticPalette() -> some View {
        modifier(TokenPilotSemanticPaletteModifier())
    }
}

// MARK: - Surface Components

/// NSVisualEffectView-backed frosted glass for macOS.
struct VisualEffectBackground: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blendingMode: NSVisualEffectView.BlendingMode = .withinWindow
    var state: NSVisualEffectView.State = .active

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
    }
}

/// Atmospheric Obsidian Studio / Alabaster Tahoe backdrop layered over behind-window vibrancy.
struct CockpitAmbientBackdrop: View {
    var accentColor: Color = TokenPilotDesign.goal

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var systemReduceTransparency
    @Environment(\.tokenPilotReduceTransparencyOverride) private var reduceTransparencyOverride

    private var reduceTransparency: Bool {
        reduceTransparencyOverride ?? systemReduceTransparency
    }

    var body: some View {
        if reduceTransparency {
            TokenPilotDesign.background
        } else {
            ZStack {
                baseGradient
                topTrailingAurora
                bottomLeadingAtmosphericWash
                if colorScheme == .dark {
                    microDotMatrix
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private var baseGradient: some View {
        Group {
            if colorScheme == .dark {
                LinearGradient(
                    colors: [
                        Color(red: 0x06 / 255, green: 0x09 / 255, blue: 0x11 / 255).opacity(0.80),
                        Color(red: 0x0B / 255, green: 0x11 / 255, blue: 0x1E / 255).opacity(0.72),
                        Color(red: 0x07 / 255, green: 0x0A / 255, blue: 0x13 / 255).opacity(0.84)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            } else {
                LinearGradient(
                    colors: [
                        Color(red: 0xF7 / 255, green: 0xF9 / 255, blue: 0xFD / 255).opacity(0.86),
                        Color(red: 0xED / 255, green: 0xF2 / 255, blue: 0xFA / 255).opacity(0.80),
                        Color(red: 0xF5 / 255, green: 0xF7 / 255, blue: 0xFC / 255).opacity(0.88)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            }
        }
    }

    private var topTrailingAurora: some View {
        RadialGradient(
            colors: colorScheme == .dark
                ? [accentColor.opacity(0.22), accentColor.opacity(0.06), .clear]
                : [accentColor.opacity(0.13), accentColor.opacity(0.03), .clear],
            center: .topTrailing,
            startRadius: 10,
            endRadius: 290
        )
    }

    private var bottomLeadingAtmosphericWash: some View {
        Group {
            if colorScheme == .dark {
                RadialGradient(
                    colors: [Color(red: 0.22, green: 0.48, blue: 0.96).opacity(0.11), .clear],
                    center: .bottomLeading,
                    startRadius: 8,
                    endRadius: 260
                )
            } else {
                RadialGradient(
                    colors: [Color(red: 0.30, green: 0.58, blue: 0.98).opacity(0.08), .clear],
                    center: .topLeading,
                    startRadius: 8,
                    endRadius: 240
                )
            }
        }
    }

    private var microDotMatrix: some View {
        Canvas { context, size in
            let step: CGFloat = 18
            let maxY = min(size.height, 190)
            let dotColor = Color.white.opacity(0.035)
            var y: CGFloat = 10
            while y < maxY {
                var x: CGFloat = 12
                while x < size.width {
                    let rect = CGRect(x: x, y: y, width: 1.2, height: 1.2)
                    context.fill(Path(ellipseIn: rect), with: .color(dotColor))
                    x += step
                }
                y += step
            }
        }
    }
}

/// Native utility surface with an opaque semantic fallback when Reduce Transparency is enabled.
/// The single surface every card in the app sits on.
///
/// This used to hand-roll Liquid Glass out of four stacked fills — `.regularMaterial`, a tint, a
/// surface colour at 46–76% opacity, and a highlight — because macOS did not offer it. macOS 26
/// does, and `glassEffect` samples what is actually behind the view, reacts to motion and lighting,
/// and carries the system's own edge treatment. Four hand-tuned opacity ramps cannot do any of that.
///
/// It is a modifier rather than a background view on purpose. Glazing a `Color.clear` behind the
/// content looks identical on its own and is not the same thing: inside a `GlassEffectContainer`
/// that form composites the card's own text into its sampling and the text comes out smeared and
/// unreadable. Applied to the content, it stays crisp — checked by rendering both.
///
/// Two things are kept rather than handed over. `reduceTransparency` still swaps in a flat opaque
/// surface, because that setting means "no translucency" and the accessibility contrast guarantees
/// in `DesignConsistencyTests` are computed against those opaque tokens. And the border stroke
/// stays: glass supplies its own rim, but in light appearance a card on a near-white background
/// loses its edge without it.
struct GlassSurface: ViewModifier {
    var cornerRadius: CGFloat = TokenPilotDesign.Radius.md
    var surface: TokenPilotDesign.Surface = .card

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var systemReduceTransparency
    @Environment(\.tokenPilotReduceTransparencyOverride) private var reduceTransparencyOverride
    @Environment(\.tokenPilotSemanticPalette) private var palette

    func body(content: Content) -> some View {
        Group {
            if reduceTransparency {
                content.background { shape.fill(palette.surface(surface)) }
            } else if #available(macOS 26.0, *) {
                content.glassEffect(.regular, in: shape)
            } else {
                content.background(.regularMaterial, in: shape)
            }
        }
        .overlay(
            shape
                .stroke(
                    palette.borderColor(emphasized: surface == .cardElevated),
                    lineWidth: palette.borderWidth(emphasized: surface == .cardElevated)
                )
                .padding(0.5)
        )
        .overlay {
            if !reduceTransparency {
                shape
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(topRimOpacity),
                                Color.white.opacity(colorScheme == .dark ? 0.04 : 0.14),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: surface == .cardElevated ? 0.95 : 0.75
                    )
                    .padding(1)
            }
        }
        .shadow(
            color: reduceTransparency ? .clear : elevationShadowColor,
            radius: elevationShadowRadius,
            x: 0,
            y: elevationShadowY
        )
    }

    private var topRimOpacity: Double {
        if colorScheme == .dark {
            return surface == .cardElevated ? 0.28 : 0.15
        }
        return surface == .cardElevated ? 0.90 : 0.65
    }

    private var elevationShadowColor: Color {
        if colorScheme == .dark {
            switch surface {
            case .cardElevated: return Color.black.opacity(0.42)
            case .card: return Color.black.opacity(0.24)
            default: return .clear
            }
        }
        switch surface {
        case .cardElevated: return Color(red: 0.06, green: 0.10, blue: 0.20).opacity(0.08)
        case .card: return Color(red: 0.06, green: 0.10, blue: 0.20).opacity(0.05)
        default: return .clear
        }
    }

    private var elevationShadowRadius: CGFloat {
        switch surface {
        case .cardElevated: return colorScheme == .dark ? 16 : 14
        case .card: return colorScheme == .dark ? 8 : 6
        default: return 0
        }
    }

    private var elevationShadowY: CGFloat {
        switch surface {
        case .cardElevated: return colorScheme == .dark ? 7 : 5
        case .card: return colorScheme == .dark ? 3 : 2
        default: return 0
        }
    }

    private var reduceTransparency: Bool {
        reduceTransparencyOverride ?? systemReduceTransparency
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }
}

extension View {
    func glassSurface(
        cornerRadius: CGFloat = TokenPilotDesign.Radius.md,
        surface: TokenPilotDesign.Surface = .card
    ) -> some View {
        modifier(GlassSurface(cornerRadius: cornerRadius, surface: surface))
    }

    @ViewBuilder
    func tokenPilotGlassButton() -> some View {
        if #available(macOS 26.0, *) {
            buttonStyle(.glass)
        } else {
            buttonStyle(.bordered)
        }
    }

    @ViewBuilder
    func tokenPilotProminentGlassButton(tint: Color) -> some View {
        if #available(macOS 26.0, *) {
            buttonStyle(.glassProminent)
                .tint(tint)
        } else {
            buttonStyle(.borderedProminent)
                .tint(tint)
        }
    }
}
