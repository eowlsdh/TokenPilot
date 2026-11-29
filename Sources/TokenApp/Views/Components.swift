import SwiftUI
import TokenCore

struct TokenPilotSectionHeader<Accessory: View>: View {
    let title: String
    var subtitle: String? = nil
    var systemImage: String? = nil
    private let accessory: Accessory
    @Environment(\.tokenPilotSemanticPalette) private var palette

    init(
        title: String,
        subtitle: String? = nil,
        systemImage: String? = nil,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.accessory = accessory()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
                titleView
                    .font(TokenPilotDesign.Typography.sectionTitle)
                    .foregroundStyle(palette.text(.primary))
                    .lineLimit(1)
                    // Korean, Japanese, and Chinese titles run longer than the English source;
                    // shrinking a little beats clipping a word.
                    .minimumScaleFactor(0.85)

                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(palette.text(.secondary))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: TokenPilotDesign.Spacing.sm)
            accessory
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var titleView: some View {
        if let systemImage {
            Label(title, systemImage: systemImage)
        } else {
            Text(title)
        }
    }
}

extension TokenPilotSectionHeader where Accessory == EmptyView {
    init(title: String, subtitle: String? = nil, systemImage: String? = nil) {
        self.init(title: title, subtitle: subtitle, systemImage: systemImage) {
            EmptyView()
        }
    }
}

struct CompactProviderStatusRow<Trailing: View>: View {
    let provider: Provider
    let title: String
    var subtitle: String? = nil
    var value: String? = nil
    var valueColor: Color? = nil
    var providerMarkDecorative = true
    var providerMarkSize: CGFloat = 28
    private let trailing: Trailing
    @Environment(\.tokenPilotSemanticPalette) private var palette

    init(
        provider: Provider,
        title: String,
        subtitle: String? = nil,
        value: String? = nil,
        valueColor: Color? = nil,
        providerMarkDecorative: Bool = true,
        providerMarkSize: CGFloat = 28,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.provider = provider
        self.title = title
        self.subtitle = subtitle
        self.value = value
        self.valueColor = valueColor
        self.providerMarkDecorative = providerMarkDecorative
        self.providerMarkSize = providerMarkSize
        self.trailing = trailing()
    }

    var body: some View {
        HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.lg) {
            ProviderSignatureMark(provider: provider, size: providerMarkSize, decorative: providerMarkDecorative)

            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xxs) {
                Text(title)
                    .font(TokenPilotDesign.Typography.cardTitle)
                    .foregroundStyle(palette.text(.primary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                if let subtitle, !subtitle.isEmpty {
                    // Tail truncation: subtitles are sentences as often as names, and cut in the
                    // middle one read "아직 신뢰할...호가 없습니다".
                    Text(subtitle)
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(palette.text(.secondary))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }

            Spacer(minLength: 0)

            if let value, !value.isEmpty {
                MetricValueText(value: value, figureFont: TokenPilotDesign.Typography.metric, wordFont: TokenPilotDesign.Typography.captionStrong)
                    .monospacedDigit()
                    .foregroundStyle(valueColor ?? palette.text(.primary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            }

            trailing
        }
        .accessibilityElement(children: .combine)
    }
}

extension CompactProviderStatusRow where Trailing == EmptyView {
    init(
        provider: Provider,
        title: String,
        subtitle: String? = nil,
        value: String? = nil,
        valueColor: Color? = nil,
        providerMarkDecorative: Bool = true,
        providerMarkSize: CGFloat = 28
    ) {
        self.init(
            provider: provider,
            title: title,
            subtitle: subtitle,
            value: value,
            valueColor: valueColor,
            providerMarkDecorative: providerMarkDecorative,
            providerMarkSize: providerMarkSize
        ) {
            EmptyView()
        }
    }
}

struct DisclosureSummaryRow: View {
    var provider: Provider? = nil
    let title: String
    var subtitle: String? = nil
    var status: String? = nil
    var statusColor: Color? = nil
    var systemImage: String? = nil
    var providerMarkDecorative = true
    var providerMarkSize: CGFloat = 28
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        if let provider {
            CompactProviderStatusRow(
                provider: provider,
                title: title,
                subtitle: subtitle,
                providerMarkDecorative: providerMarkDecorative,
                providerMarkSize: providerMarkSize
            ) {
                statusBadge
            }
        } else {
            HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.md) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(TokenPilotDesign.Typography.glyph)
                        .foregroundStyle(palette.text(.secondary))
                        .frame(width: 24, height: 24)
                        .background(palette.surface(.cardMuted))
                        .clipShape(RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous))
                        .accessibilityHidden(true)
                }

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xxs) {
                    Text(title)
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(TokenPilotDesign.Typography.caption)
                            .foregroundStyle(palette.text(.secondary))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }

                Spacer(minLength: 0)
                statusBadge
            }
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder
    private var statusBadge: some View {
        if let status, !status.isEmpty {
            StatusBadge(label: status, color: statusColor)
        }
    }
}

struct DisclosureCard<Summary: View, Content: View>: View {
    var padding: CGFloat = TokenPilotDesign.cardPadding
    var surface: TokenPilotDesign.Surface = .card
    var initiallyExpanded = false
    var accessibilityLabel: String? = nil
    var accessibilityValue: String? = nil
    /// Where the open/closed state outlives this view. Settings is torn down on every screen
    /// switch, and with state only in `@State` every card the user had opened — say a provider
    /// setup fourteen cards down, mid-paste of an API key — was closed again on the way back.
    private let remembered: Binding<Bool?>?
    private let summary: () -> Summary
    /// Held as a closure, not a built value. `content()` in the initializer looked equivalent and was
    /// not: a collapsed card constructed its whole body on every pass and threw it away. Settings is
    /// nine of these and cost 289 ms to build; the closure form is what makes collapsed mean cheap.
    private let content: () -> Content

    @State private var isExpanded: Bool
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.tokenPilotSemanticPalette) private var palette

    init(
        padding: CGFloat = TokenPilotDesign.cardPadding,
        surface: TokenPilotDesign.Surface = .card,
        initiallyExpanded: Bool = false,
        remembered: Binding<Bool?>? = nil,
        accessibilityLabel: String? = nil,
        accessibilityValue: String? = nil,
        @ViewBuilder summary: @escaping () -> Summary,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.padding = padding
        self.surface = surface
        self.initiallyExpanded = initiallyExpanded
        self.accessibilityLabel = accessibilityLabel
        self.accessibilityValue = accessibilityValue
        self.remembered = remembered
        self.summary = summary
        self.content = content
        self._isExpanded = State(initialValue: remembered?.wrappedValue ?? initiallyExpanded)
    }

    var body: some View {
        GlassCard(padding: padding, surface: surface) {
            VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.lg) {
                disclosureButton

                if isExpanded {
                    content()
                        .transition(reduceMotion ? .identity : .opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }

    @ViewBuilder
    private var disclosureButton: some View {
        let button = Button {
            toggleExpanded()
        } label: {
            HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.md) {
                summary()
                Image(systemName: "chevron.down")
                    .font(TokenPilotDesign.Typography.captionStrong)
                    .foregroundStyle(palette.text(.secondary))
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable()

        let stateValue = localized(isExpanded ? "Expanded" : "Collapsed", language: language)
        if let accessibilityLabel, let accessibilityValue {
            button
                .accessibilityLabel(accessibilityLabel)
                .accessibilityValue("\(accessibilityValue), \(stateValue)")
        } else if let accessibilityLabel {
            button
                .accessibilityLabel(accessibilityLabel)
                .accessibilityValue(stateValue)
        } else {
            button
                .accessibilityElement(children: .combine)
                .accessibilityValue(stateValue)
        }
    }

    private var reduceMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }

    private func toggleExpanded() {
        if reduceMotion {
            isExpanded.toggle()
        } else {
            withAnimation(.easeInOut(duration: 0.18)) {
                isExpanded.toggle()
            }
        }
        remembered?.wrappedValue = isExpanded
    }
}


/// A collapsible group of cards under one header.
///
/// Unlike `DisclosureCard` this adds no card chrome of its own, so the cards inside keep their own
/// surface instead of nesting a card in a card. History and Overview use it to keep a long screen
/// scannable: a reader sees the group titles first and opens only the one they came for.
struct CollapsibleSection<Content: View>: View {
    let title: String
    var subtitle: String? = nil
    var systemImage: String? = nil
    var badge: String? = nil
    var initiallyExpanded: Bool = false
    /// Deferred for the same reason as `DisclosureCard`: a collapsed group must not build its body.
    private let content: () -> Content

    @State private var isExpanded: Bool
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.tokenPilotSemanticPalette) private var palette

    init(
        title: String,
        subtitle: String? = nil,
        systemImage: String? = nil,
        badge: String? = nil,
        initiallyExpanded: Bool = false,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.badge = badge
        self.initiallyExpanded = initiallyExpanded
        self.content = content
        self._isExpanded = State(initialValue: initiallyExpanded)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.section) {
            header
            if isExpanded {
                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.section) {
                    content()
                }
                .transition(reduceMotion ? .identity : .opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private var header: some View {
        Button {
            toggle()
        } label: {
            HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.sm) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(TokenPilotDesign.Typography.glyph)
                        .foregroundStyle(palette.text(.secondary))
                        .accessibilityHidden(true)
                }

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xxs) {
                    Text(title)
                        .font(TokenPilotDesign.Typography.sectionTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(TokenPilotDesign.Typography.caption)
                            .foregroundStyle(palette.text(.secondary))
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: TokenPilotDesign.Spacing.sm)

                if let badge, !badge.isEmpty {
                    Text(badge)
                        .font(TokenPilotDesign.Typography.micro)
                        .monospacedDigit()
                        .foregroundStyle(palette.text(.secondary))
                        .padding(.horizontal, TokenPilotDesign.Spacing.sm)
                        .padding(.vertical, TokenPilotDesign.Spacing.xxs)
                        .background(palette.surface(.chip), in: Capsule())
                        .accessibilityHidden(true)
                }

                Image(systemName: "chevron.down")
                    .font(TokenPilotDesign.Typography.captionStrong)
                    .foregroundStyle(palette.text(.secondary))
                    .rotationEffect(.degrees(isExpanded ? 180 : 0))
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .frame(minHeight: 28)
        }
        .buttonStyle(.plain)
        .focusable()
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityLabel(badge.map { "\(title), \($0)" } ?? title)
        .accessibilityValue(localized(isExpanded ? "Expanded" : "Collapsed", language: language))
        .accessibilityHint(localized("Show or hide this group", language: language))
    }

    private var reduceMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }

    private func toggle() {
        if reduceMotion {
            isExpanded.toggle()
        } else {
            withAnimation(.easeInOut(duration: 0.18)) {
                isExpanded.toggle()
            }
        }
    }
}

struct TokenPilotSeparator: View {
    var axis: Axis = .horizontal
    var length: CGFloat? = nil

    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        Rectangle()
            .fill(palette.separatorColor)
            .frame(width: width, height: height)
            .accessibilityHidden(true)
    }


    private var width: CGFloat? {
        switch axis {
        case .horizontal:
            return length
        case .vertical:
            return palette.borderWidth()
        }
    }

    private var height: CGFloat? {
        switch axis {
        case .horizontal:
            return palette.borderWidth()
        case .vertical:
            return length
        }
    }
}


/// Each provider's official mark, drawn the way its own app icon is: a brand-colour tile with a
/// white glyph, or the provider's own tile where it publishes one. These replaced SF Symbols picked
/// to suggest each provider (a brain for Claude, a dollar sign for DeepSeek), which read as
/// placeholders. Sources and colours are listed in docs/provider-marks.md.
enum ProviderMarkAsset {
    enum Style {
        /// A single-colour mark, drawn white on the brand colour.
        case glyph(background: Color)
        /// A mark that is already a full tile.
        case tile
        /// A full-colour mark on a plain tile, inset by a fraction of the tile.
        case onTile(background: Color, inset: CGFloat)
    }

    static func style(for provider: Provider) -> Style {
        switch provider {
        case .claude: return .glyph(background: Color(red: 0xD9 / 255, green: 0x77 / 255, blue: 0x57 / 255))
        case .deepseek: return .glyph(background: Color(red: 0x57 / 255, green: 0x86 / 255, blue: 0xFE / 255))
        case .minimax: return .glyph(background: Color(red: 0xE7 / 255, green: 0x35 / 255, blue: 0x62 / 255))
        case .openrouter: return .glyph(background: Color(red: 0x94 / 255, green: 0xA3 / 255, blue: 0xB8 / 255))
        case .codex, .jetbrains, .opencode: return .glyph(background: .black)
        case .kiro, .xai, .commandcode: return .tile
        case .zai: return .onTile(background: .black, inset: 0.14)
        case .gemini: return .onTile(background: .white, inset: 0.18)
        }
    }

    @MainActor static func image(for provider: Provider) -> NSImage? {
        if let cached = cache[provider] { return cached }
        let image = bundledImage(named: "ProviderMark-\(provider.rawValue)")
        cache[provider] = image
        return image
    }

    /// TokenPilot's own icon, for the popover header.
    @MainActor static let appMark: NSImage? = bundledImage(named: "TokenPilotMark")

    @MainActor private static var cache: [Provider: NSImage?] = [:]

    private static func bundledImage(named name: String) -> NSImage? {
        let url = bundles.lazy.compactMap { bundle in
            bundle.url(forResource: name, withExtension: "svg") ?? bundle.url(forResource: name, withExtension: "png")
        }.first
        return url.flatMap(NSImage.init(contentsOf:))
    }

    /// The Xcode build copies resources into the app itself; build.sh ships SwiftPM's resource
    /// bundle inside the app; `swift run` and DEBUG renders find that bundle beside the binary.
    private static let bundles: [Bundle] = {
        let name = TokenPilotLocalizer.resourceBundleName
        var candidates = [Bundle.main.bundleURL]
        if let resources = Bundle.main.resourceURL {
            candidates.append(resources.appendingPathComponent(name))
        }
        if let executable = Bundle.main.executableURL {
            candidates.append(executable.deletingLastPathComponent().appendingPathComponent(name))
        }
        return candidates.compactMap(Bundle.init(url:))
    }()
}

struct ProviderSignatureMark: View {
    let provider: Provider
    var size: CGFloat = 28
    var decorative: Bool = true
    /// The staggered reveal is a launch flourish. Replayed on every appearance, it scaled every icon
    /// in again on each tab switch and on scroll — and kept the display cycle animating for well
    /// over a second after each switch, on the screen transitions that were already the CPU cost.
    @MainActor private static var hasRevealed = false
    @State private var isVisible = ProviderSignatureMark.hasRevealed
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        Group {
            if let image = ProviderMarkAsset.image(for: provider) {
                officialMark(image)
            } else {
                symbolMark
            }
        }
        .frame(width: size, height: size)
        .scaleEffect(isRevealed ? 1 : 0.92)
        .onAppear {
            reveal()
        }
        .accessibilityHidden(decorative)
        .accessibilityLabel(TokenPilotLocalizer.localized(provider.displayName, language: language))
    }

    private var reduceMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }


    private var isRevealed: Bool {
        reduceMotion || isVisible
    }

    private func reveal() {
        guard !isVisible else { return }
        Self.hasRevealed = true
        if reduceMotion {
            isVisible = true
        } else {
            withAnimation(.spring(response: 0.72, dampingFraction: 0.78).delay(provider.startupDelay)) {
                isVisible = true
            }
        }
    }

    private var tileShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
    }

    @ViewBuilder
    private func officialMark(_ image: NSImage) -> some View {
        ZStack {
            switch ProviderMarkAsset.style(for: provider) {
            case .glyph(let background):
                tileShape.fill(background)
                Image(nsImage: image)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.white)
                    .padding(size * 0.22)
            case .tile:
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            case .onTile(let background, let inset):
                tileShape.fill(background)
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(size * inset)
            }
        }
        .frame(width: size, height: size)
        .clipShape(tileShape)
        // A hairline so a black tile does not dissolve into a dark card.
        .overlay(tileShape.strokeBorder(.white.opacity(0.12), lineWidth: 0.5))
        .scaleEffect(isRevealed ? 1 : 0.78)
    }

    private var symbolMark: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.34, style: .continuous)
                .fill(palette.surface(.cardElevated))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.34, style: .continuous)
                        .stroke(
                            palette.borderColor(),
                            lineWidth: palette.borderWidth()
                        )
                )

            providerGlyph
                .scaleEffect(isRevealed ? 1 : 0.78)
        }
    }

    private var providerGlyph: some View {
        Image(systemName: provider.iconName)
            .font(.system(size: size * 0.42, weight: .semibold))
            .symbolRenderingMode(.monochrome)
            .foregroundStyle(palette.accent(for: provider))
            .frame(width: size * 0.62, height: size * 0.62)
    }
}

struct TokenPilotBrandMark: View {
    /// Once per launch, for the same reason as `ProviderSignatureMark`.
    @MainActor private static var hasRevealed = false
    @State private var isVisible = TokenPilotBrandMark.hasRevealed
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        Group {
            // The app's own icon. A "TP" typed in a monospaced face stood in for it and looked
            // like a placeholder beside the providers' official marks.
            if let icon = ProviderMarkAsset.appMark {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .scaleEffect(isRevealed ? 1 : 0.9)
            } else {
                ZStack {
                    RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.md, style: .continuous)
                        .fill(palette.surface(.cardElevated))
                        .overlay(
                            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.md, style: .continuous)
                                .stroke(
                                    palette.borderColor(),
                                    lineWidth: palette.borderWidth()
                                )
                        )
                    Text("TP")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundStyle(palette.text(.primary))
                }
            }
        }
        .frame(width: 26, height: 26)
        .onAppear {
            guard !isVisible else { return }
            Self.hasRevealed = true
            if reduceMotion {
                isVisible = true
            } else {
                withAnimation(.spring(response: 0.7, dampingFraction: 0.74)) {
                    isVisible = true
                }
            }
        }
        .accessibilityHidden(true)
    }

    private var reduceMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }

    private var isRevealed: Bool {
        reduceMotion || isVisible
    }
}


private extension Provider {
    var startupDelay: Double {
        switch self {
        case .claude: return 0.04
        case .codex: return 0.10
        case .gemini: return 0.16
        case .deepseek: return 0.22
        case .xai: return 0.28
        case .opencode: return 0.34
        case .kiro: return 0.40
        case .jetbrains: return 0.46
        case .minimax: return 0.52
        case .zai: return 0.58
        case .openrouter: return 0.64
        case .commandcode: return 0.70
        }
    }
}

struct MetricRow: View {
    let label: String
    let value: String
    var detail: String? = nil
    var labelWidth: CGFloat = 58
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: TokenPilotDesign.Spacing.md) {
            Text(label)
                .font(TokenPilotDesign.Typography.label)
                .foregroundStyle(palette.text(.secondary))
                .lineLimit(1)
                .frame(width: labelWidth, alignment: .leading)

            Text(value)
                .font(TokenPilotDesign.Typography.metric)
                .foregroundStyle(palette.text(.primary))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.82)

            if let detail, !detail.isEmpty {
                Spacer(minLength: TokenPilotDesign.Spacing.md)
                Text(detail)
                    .font(TokenPilotDesign.Typography.label)
                    .foregroundStyle(palette.text(.secondary))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.78)
            } else {
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

struct ProgressLine: View {
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.tokenPilotSemanticPalette) private var palette
    @Environment(\.tokenPilotDifferentiateWithoutColor) private var differentiateWithoutColor

    let percent: Int?
    let color: Color?
    var accessibilityLabel: String? = nil
    var accessibilityValue: String? = nil
    var isDecorative: Bool = false

    var body: some View {
        HStack(spacing: 0) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    ProgressTrack(palette: palette)
                    ProgressFill(
                        color: color ?? palette.status(.neutral),
                        width: progressWidth(in: geo.size.width),
                        capHeight: progressHeight,
                        hatched: differentiateWithoutColor
                    )
                }
            }
            // Full width: capped at 112 pt, the bar stopped a third of the way across every card
            // and read as unfinished.
            .frame(maxWidth: .infinity, minHeight: progressHeight, maxHeight: progressHeight)
        }
        .frame(height: progressHeight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel ?? localized("Progress", language: language))
        .accessibilityValue(accessibilityValue ?? progressAssistiveText)
        .accessibilityHidden(isDecorative)
    }


    private var progressAssistiveText: String {
        guard let percent else { return localized("Unavailable", language: language) }
        return "\(clampedPercent(percent))%"
    }

    private var progressHeight: CGFloat {
        palette.colorSchemeContrast == .increased ? 5 : 4
    }

    private var minimumVisibleWidth: CGFloat {
        progressHeight
    }

    private func progressWidth(in width: CGFloat) -> CGFloat {
        guard let percent else { return 0 }
        let clamped = clampedPercent(percent)
        return max(clamped == 0 ? 0 : minimumVisibleWidth, width * CGFloat(Double(clamped) / 100.0))
    }

    private func clampedPercent(_ percent: Int) -> Int {
        min(max(percent, 0), 100)
    }

    private struct ProgressTrack: View {
        let palette: TokenPilotDesign.SemanticPalette

        var body: some View {
            Capsule()
                .fill(palette.surface(.progressTrack))
                .overlay(ProgressBorder(palette: palette))
        }
    }

    private struct ProgressBorder: View {
        let palette: TokenPilotDesign.SemanticPalette

        var body: some View {
            Capsule()
                .stroke(
                    palette.borderColor(),
                    lineWidth: palette.borderWidth()
                )
        }
    }

    private struct ProgressFill: View {
        let color: Color
        let width: CGFloat
        let capHeight: CGFloat
        let hatched: Bool

        var body: some View {
            ZStack {
                Capsule()
                    .fill(color)

                if hatched {
                    DiagonalHatch()
                        .stroke(
                            Color(white: 1.0).opacity(capHeight >= 5 ? 0.34 : 0.26),
                            lineWidth: 1
                        )
                        .clipShape(Capsule())
                } else {
                    // Subtle top gloss for premium depth; keeps the fill readable.
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [Color(white: 1.0).opacity(0.22), Color.clear],
                                startPoint: .top,
                                endPoint: .center
                            )
                        )
                }
            }
            .frame(width: width, height: capHeight)
        }
    }

    /// Diagonal hatch used to convey progress without relying on color (Differentiate Without Color).
    private struct DiagonalHatch: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            let spacing: CGFloat = 4
            guard rect.width > 0, rect.height > 0 else { return path }
            var x = rect.minX
            while x <= rect.maxX + rect.height {
                path.move(to: CGPoint(x: x, y: rect.maxY))
                path.addLine(to: CGPoint(x: x - rect.height, y: rect.minY))
                x += spacing
            }
            return path
        }
    }
}

struct EmptyInlineState: View {
    let text: String
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        Text(text)
            .font(TokenPilotDesign.Typography.caption)
            .foregroundStyle(palette.text(.secondary))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, TokenPilotDesign.Spacing.xxs)
    }
}

/// A value such as "42% 남음", "残り 42%" or "$8.04": the figure in a monospaced metric face and
/// the words around it in the proportional one. One monospaced face for both spread Hangul like a
/// typewriter ("42%  남음"). The space between figure and word is the word's, kerned a little,
/// so a 38 pt figure is neither jammed against a 17 pt word nor a monospaced space away from it.
struct MetricValueText: View {
    let value: String
    let figureFont: Font
    let wordFont: Font
    var figureTracking: CGFloat = 0

    var body: some View {
        Text(Self.attributed(value, figureFont: figureFont, wordFont: wordFont, figureTracking: figureTracking))
    }

    static func attributed(_ value: String, figureFont: Font, wordFont: Font, figureTracking: CGFloat = 0) -> AttributedString {
        // No figure at all ("사용 불가", "—"): words, so they are not spread out in the number face.
        guard let match = value.firstMatch(of: /[$€£¥₩]?[0-9][0-9.,:]*[%A-Za-z]*/) else {
            var whole = AttributedString(value)
            whole.font = value.contains(where: \.isLetter) ? wordFont : figureFont
            return whole
        }
        var figure = AttributedString(match.output)
        figure.font = figureFont
        if figureTracking != 0 {
            figure.kern = figureTracking
        }
        return words(value[..<match.range.lowerBound], font: wordFont) + figure + words(value[match.range.upperBound...], font: wordFont)
    }

    private static func words(_ text: Substring, font: Font) -> AttributedString {
        var result = AttributedString()
        for character in text {
            var piece = AttributedString(String(character))
            piece.font = font
            if character.isWhitespace {
                piece.kern = 3
            }
            result += piece
        }
        return result
    }
}

struct EmptyStateCard: View {
    let icon: String
    let title: String
    let message: String
    /// An optional next step. History drew its own two empty cards — a larger icon tile, another
    /// radius, other spacing — only to add this button.
    var actionLabel: String? = nil
    var action: (() -> Void)? = nil
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        GlassCard {
            HStack(alignment: action == nil ? .center : .top, spacing: TokenPilotDesign.Spacing.lg) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.status(.goal))
                    .frame(width: 24, height: 24)
                    .background(palette.status(.goal).opacity(palette.colorSchemeContrast == .increased ? 0.16 : 0.10))
                    .overlay {
                        RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous)
                            .stroke(
                                palette.status(.goal).opacity(palette.colorSchemeContrast == .increased ? 0.45 : 0.28),
                                lineWidth: palette.borderWidth()
                            )
                    }
                    .clipShape(RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xxs) {
                    Text(title)
                        .font(TokenPilotDesign.Typography.cardTitle)
                        .foregroundStyle(palette.text(.primary))
                    Text(message)
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(palette.text(.secondary))
                        .fixedSize(horizontal: false, vertical: true)
                    if let actionLabel, let action {
                        CockpitActionButton(
                            title: actionLabel,
                            tint: palette.status(.calm),
                            isProminent: true,
                            action: action
                        )
                        .padding(.top, TokenPilotDesign.Spacing.xs)
                    }
                }

                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

struct StatusBadge: View {
    let label: String
    let color: Color?
    var systemImage: String? = nil

    @Environment(\.tokenPilotSemanticPalette) private var palette

    init(label: String, color: Color? = nil, systemImage: String? = nil) {
        self.label = label
        self.color = color
        self.systemImage = systemImage
    }

    var body: some View {
        HStack(spacing: TokenPilotDesign.Spacing.xs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(TokenPilotDesign.Typography.chipGlyph)
                    .accessibilityHidden(true)
            }

            Text(label)
        }
        .font(TokenPilotDesign.Typography.badge)
        .monospacedDigit()
        .lineLimit(1)
        .padding(.horizontal, TokenPilotDesign.Spacing.sm)
        .padding(.vertical, 2)
        .foregroundStyle(color ?? palette.status(.trust))
        .background {
            Capsule()
                .fill(palette.surface(.badge))
        }
        .overlay {
            Capsule()
                .stroke(
                    palette.borderColor().opacity(0.55),
                    lineWidth: palette.borderWidth()
                )
        }
        .clipShape(Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

}

struct SemanticChip: View {
    enum Role {
        case neutral
        case truth
        case action
        case success
        case warning
        case danger

        var statusRole: TokenPilotDesign.StatusRole {
            switch self {
            case .neutral: return .neutral
            case .truth: return .trust
            case .action: return .goal
            case .success: return .calm
            case .warning: return .warning
            case .danger: return .danger
            }
        }

        /// Non-color glyph used when "Differentiate Without Color" is enabled so status is
        /// communicated independently of hue.
        var differentiationGlyph: String? {
            switch self {
            case .neutral: return "smallcircle.filled.circle"
            case .truth: return "checkmark.seal"
            case .action: return "arrow.right.circle"
            case .success: return "checkmark.circle"
            case .warning: return "exclamationmark.triangle"
            case .danger: return "exclamationmark.octagon"
            }
        }
    }

    let label: String
    var systemImage: String? = nil
    private let color: Color?
    private let role: Role?

    @Environment(\.tokenPilotSemanticPalette) private var palette
    @Environment(\.tokenPilotDifferentiateWithoutColor) private var differentiateWithoutColor

    init(label: String, systemImage: String? = nil, color: Color? = nil) {
        self.label = label
        self.systemImage = systemImage
        self.color = color
        self.role = nil
    }

    init(label: String, systemImage: String? = nil, role: Role) {
        self.label = label
        self.systemImage = systemImage
        self.color = nil
        self.role = role
    }

    var body: some View {
        HStack(spacing: TokenPilotDesign.Spacing.xs) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(TokenPilotDesign.Typography.chipGlyph)
                    .accessibilityHidden(true)
            } else if differentiateWithoutColor, let glyph = role?.differentiationGlyph {
                Image(systemName: glyph)
                    .font(TokenPilotDesign.Typography.chipGlyph.weight(.bold))
                    .accessibilityHidden(true)
            }

            Text(label)
                .font(TokenPilotDesign.Typography.micro)
                .lineLimit(1)
                .minimumScaleFactor(0.82)
        }
        .padding(.horizontal, TokenPilotDesign.Spacing.sm)
        .padding(.vertical, 2)
        .foregroundStyle(foregroundColor)
        .background {
            Capsule()
                .fill(palette.surface(.chip))
        }
        .overlay {
            Capsule()
                .stroke(
                    palette.borderColor().opacity(0.55),
                    lineWidth: palette.borderWidth()
                )
        }
        .clipShape(Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(label)
    }

    private var foregroundColor: Color {
        if let color {
            return color
        }
        return palette.status(role?.statusRole ?? .trust)
    }
}

struct GlassCard<Content: View>: View {
    var padding: CGFloat = TokenPilotDesign.cardPadding
    var surface: TokenPilotDesign.Surface = .card
    var cornerRadius: CGFloat = TokenPilotDesign.cardRadius
    var accentGlow: Color? = nil
    var topAccentEdge: Color? = nil
    private let content: Content

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var systemReduceTransparency
    @Environment(\.tokenPilotReduceTransparencyOverride) private var reduceTransparencyOverride

    private var reduceTransparency: Bool {
        reduceTransparencyOverride ?? systemReduceTransparency
    }

    init(
        padding: CGFloat = TokenPilotDesign.cardPadding,
        surface: TokenPilotDesign.Surface = .card,
        cornerRadius: CGFloat = TokenPilotDesign.cardRadius,
        accentGlow: Color? = nil,
        topAccentEdge: Color? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.surface = surface
        self.cornerRadius = cornerRadius
        self.accentGlow = accentGlow
        self.topAccentEdge = topAccentEdge
        self.content = content()
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if !reduceTransparency {
                depthGlazeLayer
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            if let topAccentEdge, !reduceTransparency {
                RadialGradient(
                    colors: [
                        topAccentEdge.opacity(colorScheme == .dark ? 0.09 : 0.05),
                        Color.clear
                    ],
                    center: .topLeading,
                    startRadius: 2,
                    endRadius: 150
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }

            if let accentGlow, !reduceTransparency {
                RadialGradient(
                    colors: [
                        accentGlow.opacity(colorScheme == .dark ? 0.10 : 0.07),
                        accentGlow.opacity(colorScheme == .dark ? 0.03 : 0.02),
                        Color.clear
                    ],
                    center: .topTrailing,
                    startRadius: 4,
                    endRadius: 220
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }

            content
                .padding(padding)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .overlay(alignment: .top) {
            if let topAccentEdge {
                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.clear,
                                topAccentEdge.opacity(colorScheme == .dark ? 0.85 : 0.72),
                                topAccentEdge.opacity(colorScheme == .dark ? 0.35 : 0.28),
                                Color.clear
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 2)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .glassSurface(cornerRadius: cornerRadius, surface: surface)
    }

    private var depthGlazeLayer: some View {
        Group {
            if colorScheme == .dark {
                LinearGradient(
                    colors: [
                        Color.white.opacity(surface == .cardElevated ? 0.03 : 0.015),
                        Color.clear
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else {
                LinearGradient(
                    colors: [
                        Color.white.opacity(surface == .cardElevated ? 0.65 : 0.45),
                        Color.white.opacity(0.30)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
    }
}

/// Live ticking countdown to a reset moment. Ticks every second, or once a minute with Reduce
/// Motion — which is about movement, not about the time being right; the static text it used to
/// show stayed wrong until something else redrew. Hidden from VoiceOver because the parent card
/// already announces the reset via its accessibility label, so ticks never spam the reader.
struct LiveResetCountdown: View {
    let resetAt: Date
    @Environment(\.tokenPilotLanguage) private var language
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.tokenPilotReduceMotionOverride) private var reduceMotionOverride

    private var reduceMotion: Bool {
        reduceMotionOverride ?? systemReduceMotion
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: reduceMotion ? 60 : 1)) { context in
            Text(TokenPilotFormatters.countdown(until: resetAt, now: context.date, showsSeconds: !reduceMotion, language: language))
                .monospacedDigit()
                .accessibilityHidden(true)
        }
    }
}
