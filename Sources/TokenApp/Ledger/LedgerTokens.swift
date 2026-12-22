import SwiftUI
import AppKit
import TokenCore

// Ledger design tokens for the v2 popover and Inspector.
// Source of truth for the visual language: docs/redesign-v2/03-design-ledger.md.
// The short version: opaque neutral surfaces, 1px hairlines, 6/8px radii, fixed-width digits,
// no gradients, no glass, colour only where a number is actually at risk. Selection uses the
// accent colour the user chose in macOS.

enum LedgerMetrics {
    static let popoverWidth: CGFloat = 420
    static let popoverHeight: CGFloat = 600
    static let inspectorWidth: CGFloat = 1020
    static let inspectorHeight: CGFloat = 700
    static let radiusControl: CGFloat = 6
    static let radiusPanel: CGFloat = 8
    static let hairline: CGFloat = 1
    /// One provider in the board's table, and one window's column inside it.
    static let rowHeight: CGFloat = 46
    static let cellWidth: CGFloat = 82
    static let gutter: CGFloat = 16
}

extension Color {
    init(ledgerHex hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }
}

enum LedgerPalette {
    static func background(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(ledgerHex: 0x1C1C1E) : Color(ledgerHex: 0xFFFFFF)
    }
    static func surface(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(ledgerHex: 0x242426) : Color(ledgerHex: 0xF4F4F5)
    }
    static func surfaceRaised(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(ledgerHex: 0x303033) : Color(ledgerHex: 0xE9E9EB)
    }
    static func border(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(ledgerHex: 0x39393C) : Color(ledgerHex: 0xDCDCDF)
    }
    static func borderStrong(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(ledgerHex: 0x59595D) : Color(ledgerHex: 0xB9B9BD)
    }
    static func text(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(ledgerHex: 0xF0F0F1) : Color(ledgerHex: 0x19191A)
    }
    static func textMuted(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(ledgerHex: 0xABABAF) : Color(ledgerHex: 0x56565A)
    }
    static func textFaint(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(ledgerHex: 0x929296) : Color(ledgerHex: 0x6B6B6F)
    }
    /// A quota bar that is doing fine: ink, a step back from the number beside it.
    static func meter(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(ledgerHex: 0xC4C4C8) : Color(ledgerHex: 0x46464A)
    }
    static func ok(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(ledgerHex: 0x3CC46F) : Color(ledgerHex: 0x147A3A)
    }
    static func warning(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(ledgerHex: 0xF0A93B) : Color(ledgerHex: 0xA04A08)
    }
    static func danger(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(ledgerHex: 0xFF6B66) : Color(ledgerHex: 0xB91C1C)
    }
    static func fill(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.05)
    }

    /// The colour a quota number is allowed to wear. A healthy one wears none, so amber and red are
    /// the only things on the board that call for attention.
    static func risk(_ risk: CapacityRisk, _ scheme: ColorScheme) -> Color {
        switch risk {
        case .critical: return danger(scheme)
        case .warning: return warning(scheme)
        case .stale, .unavailable: return textFaint(scheme)
        case .informational, .normal: return text(scheme)
        }
    }

    static func bar(_ risk: CapacityRisk, _ scheme: ColorScheme) -> Color {
        switch risk {
        case .critical, .warning, .stale, .unavailable: return self.risk(risk, scheme)
        case .informational, .normal: return meter(scheme)
        }
    }
}

enum LedgerType {
    static func label(_ size: CGFloat = 11, _ weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight)
    }
    static func title(_ size: CGFloat = 13, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight)
    }
    /// Fixed-width digits keep columns aligned and stop a percentage from breathing.
    static func number(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight).monospacedDigit()
    }
}

/// Hairline-bordered opaque panel. No shadow, no gradient, no nested cards.
struct LedgerPanel<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    var padding: CGFloat = 14
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: LedgerMetrics.radiusPanel, style: .continuous)
                    .fill(LedgerPalette.surface(scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: LedgerMetrics.radiusPanel, style: .continuous)
                    .stroke(LedgerPalette.border(scheme), lineWidth: LedgerMetrics.hairline)
            )
    }
}

/// Thin quota bar with an optional "time elapsed in window" tick.
///
/// `fraction` is the shown value (remaining or used) as 0...1. `elapsedFraction` is how far the
/// window's clock has run: a tick to its right means the bar is being consumed faster than time.
struct LedgerBar: View {
    @Environment(\.colorScheme) private var scheme
    var fraction: Double
    var elapsedFraction: Double?
    var color: Color
    var height: CGFloat = 5

    private var tickHeight: CGFloat { height + 5 }

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let clamped = min(max(fraction, 0), 1)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(LedgerPalette.border(scheme).opacity(0.55))
                    .frame(height: height)
                Capsule()
                    .fill(color)
                    .frame(width: clamped > 0 ? max(width * clamped, 2) : 0, height: height)
                if let elapsedFraction {
                    Rectangle()
                        .fill(LedgerPalette.text(scheme).opacity(0.55))
                        .frame(width: 1, height: tickHeight)
                        .offset(x: max(0, min(width * min(max(elapsedFraction, 0), 1), width - 1)) - 0.5)
                }
            }
            .frame(height: tickHeight, alignment: .center)
        }
        .frame(height: tickHeight)
    }
}

/// The hero's bar, cut into the hours or days the window is made of. The mark is where the clock is now.
struct LedgerRuler: View {
    @Environment(\.colorScheme) private var scheme
    var fraction: Double
    var elapsedFraction: Double?
    var divisions: Int
    var color: Color

    private let height: CGFloat = 10
    private let gap: CGFloat = 2

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            ZStack(alignment: .leading) {
                blocks.foregroundStyle(LedgerPalette.border(scheme))
                blocks.foregroundStyle(color)
                    .mask(alignment: .leading) {
                        Rectangle().frame(width: width * min(max(fraction, 0), 1))
                    }
                if let elapsedFraction {
                    Rectangle()
                        .fill(LedgerPalette.text(scheme))
                        .frame(width: 1.5, height: height + 8)
                        .background(Rectangle().fill(LedgerPalette.background(scheme)).frame(width: 5.5, height: height))
                        .offset(x: min(width * min(max(elapsedFraction, 0), 1), width - 1.5))
                }
            }
            .frame(height: height + 8)
        }
        .frame(height: height + 8)
        .accessibilityHidden(true)
    }

    private var blocks: some View {
        HStack(spacing: gap) {
            ForEach(0..<max(divisions, 1), id: \.self) { _ in
                RoundedRectangle(cornerRadius: 1.5, style: .continuous).frame(height: height)
            }
        }
    }
}

/// One-line status chip. Always text + tone, never colour alone.
struct LedgerChip: View {
    @Environment(\.colorScheme) private var scheme
    let text: String
    var tone: Color? = nil

    var body: some View {
        let color = tone ?? LedgerPalette.textMuted(scheme)
        Text(text)
            .font(LedgerType.label(10, .medium))
            .foregroundStyle(color)
            .lineLimit(1)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(color.opacity(0.10))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(color.opacity(0.35), lineWidth: LedgerMetrics.hairline)
            )
    }
}

/// Small borderless icon button that only shows its plate on hover.
struct LedgerIconButton: View {
    @Environment(\.colorScheme) private var scheme
    let systemName: String
    let help: String
    var isSpinning: Bool = false
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(hovered ? LedgerPalette.text(scheme) : LedgerPalette.textMuted(scheme))
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: LedgerMetrics.radiusControl, style: .continuous)
                        .fill(hovered ? LedgerPalette.fill(scheme) : Color.clear)
                )
                .rotationEffect(.degrees(isSpinning ? 360 : 0))
                .animation(isSpinning ? .linear(duration: 0.9).repeatForever(autoreverses: false) : .default, value: isSpinning)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .help(help)
        .accessibilityLabel(help)
    }
}

/// The answer to the last thing the user did: saved, sent, or why not. Stays until it is closed or
/// replaced, and takes no space when there is nothing to say.
struct LedgerBanner: View {
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.colorScheme) private var scheme
    @Environment(\.controlActiveState) private var windowState

    var body: some View {
        if let message = model.bannerMessage {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: model.bannerIsProblem ? "exclamationmark.triangle.fill" : "info.circle")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(model.bannerIsProblem ? LedgerPalette.warning(scheme) : LedgerPalette.textMuted(scheme))
                    .accessibilityHidden(true)
                Text(message)
                    .font(LedgerType.label(11))
                    .foregroundStyle(LedgerPalette.text(scheme))
                    .lineLimit(2)
                    .help(message)
                    .accessibilityLabel(spoken(message))
                Spacer(minLength: 0)
                LedgerTextLink(title: model.t("Dismiss")) { model.bannerMessage = nil }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(LedgerPalette.surfaceRaised(scheme))
            .overlay(alignment: .bottom) { LedgerDivider() }
            .onAppear { announce(message) }
            .onChange(of: message) { _, newMessage in announce(newMessage) }
        }
    }

    /// The icon says "problem" to people who can see it.
    private func spoken(_ message: String) -> String {
        model.bannerIsProblem ? "\(model.t("Problem")): \(message)" : message
    }

    /// Several windows can show the same banner. Only the one in use reads it out.
    private func announce(_ message: String) {
        guard windowState == .key else { return }
        AccessibilityNotification.Announcement(spoken(message)).post()
    }
}

/// Section heading in the board: small muted caps-like label + optional trailing count.
struct LedgerSectionHeader<Trailing: View>: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(LedgerType.label(11, .semibold))
                .foregroundStyle(LedgerPalette.textMuted(scheme))
            Spacer(minLength: 0)
            trailing()
        }
    }
}

/// Provider mark from the bundled official assets, falling back to an SF Symbol.
/// Uses the same glyph/tile treatment as the rest of the app so a dark logo never dissolves
/// into the dark background.
struct LedgerMark: View {
    let provider: Provider
    var size: CGFloat = 18

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
    }

    var body: some View {
        Group {
            if let image = ProviderMarkAsset.image(for: provider) {
                switch ProviderMarkAsset.style(for: provider) {
                case .glyph(let background):
                    shape.fill(background)
                        .overlay(
                            Image(nsImage: image)
                                .renderingMode(.template)
                                .resizable()
                                .scaledToFit()
                                .foregroundStyle(.white)
                                .padding(size * 0.22)
                        )
                case .tile:
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFill()
                case .onTile(let background, let inset):
                    shape.fill(background)
                        .overlay(
                            Image(nsImage: image)
                                .resizable()
                                .scaledToFit()
                                .padding(size * inset)
                        )
                }
            } else {
                shape.fill(LedgerPalette.surfaceRaised(.dark))
                    .overlay(
                        Image(systemName: provider.iconName)
                            .font(.system(size: size * 0.55, weight: .semibold))
                            .foregroundStyle(LedgerPalette.textMuted(.dark))
                    )
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(shape.strokeBorder(.white.opacity(0.12), lineWidth: 0.5))
        .accessibilityHidden(true)
    }
}

/// Switch drawn with shapes instead of NSSwitch: same look in the app and in the ImageRenderer
/// design preview (AppKit controls do not draw there).
struct LedgerSwitch: View {
    @Environment(\.colorScheme) private var scheme
    let isOn: Bool
    var help: String? = nil
    let onChange: (Bool) -> Void

    var body: some View {
        Button {
            onChange(!isOn)
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? Color.accentColor : LedgerPalette.borderStrong(scheme))
                    .frame(width: 30, height: 17)
                Circle()
                    .fill(Color.white)
                    .frame(width: 13, height: 13)
                    .padding(2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help ?? "")
        .accessibilityLabel(help ?? "")
        .accessibilityValue(isOn ? "On" : "Off")
    }
}

/// Compact dropdown. A Menu in the app; a static plate in headless renders where NSMenu labels
/// do not lay out.
struct LedgerMenuPicker<Value: Hashable>: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.ledgerHeadless) private var headless
    let options: [(value: Value, label: String)]
    let selection: Value
    let onSelect: (Value) -> Void

    private var currentLabel: String {
        options.first { $0.value == selection }?.label ?? "—"
    }

    var body: some View {
        if headless {
            plate
        } else {
            Menu {
                ForEach(Array(options.enumerated()), id: \.offset) { _, option in
                    Button(option.label) { onSelect(option.value) }
                }
            } label: {
                plate
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
    }

    private var plate: some View {
        HStack(spacing: 6) {
            Text(currentLabel)
                .font(LedgerType.label(12))
                .foregroundStyle(LedgerPalette.text(scheme))
                .lineLimit(1)
            Spacer(minLength: 4)
            Image(systemName: "chevron.down")
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(LedgerPalette.textFaint(scheme))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(minWidth: 110)
        .background(
            RoundedRectangle(cornerRadius: LedgerMetrics.radiusControl, style: .continuous)
                .fill(LedgerPalette.surface(scheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: LedgerMetrics.radiusControl, style: .continuous)
                .stroke(LedgerPalette.border(scheme), lineWidth: LedgerMetrics.hairline)
        )
    }
}

/// Text field with the Ledger plate. In headless renders it draws the value as static text
/// because NSTextField is not rendered by ImageRenderer.
struct LedgerTextField: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.ledgerHeadless) private var headless
    let placeholder: String
    @Binding var text: String
    var monospaced: Bool = false
    var secure: Bool = false

    private var font: Font {
        monospaced ? LedgerType.number(12, .regular) : LedgerType.label(12)
    }

    var body: some View {
        Group {
            if headless {
                Text(text.isEmpty ? placeholder : (secure && !text.isEmpty ? String(repeating: "•", count: min(text.count, 12)) : text))
                    .font(font)
                    .foregroundStyle(text.isEmpty ? LedgerPalette.textFaint(scheme) : LedgerPalette.text(scheme))
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else if secure {
                SecureField(placeholder, text: $text)
                    .textFieldStyle(.plain)
                    .font(font)
            } else {
                TextField(placeholder, text: $text)
                    .textFieldStyle(.plain)
                    .font(font)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: LedgerMetrics.radiusControl, style: .continuous)
                .fill(LedgerPalette.surfaceRaised(scheme))
        )
        .overlay(
            RoundedRectangle(cornerRadius: LedgerMetrics.radiusControl, style: .continuous)
                .stroke(LedgerPalette.border(scheme), lineWidth: LedgerMetrics.hairline)
        )
    }
}

/// Hairline divider matched to the panel border.
struct LedgerDivider: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Rectangle()
            .fill(LedgerPalette.border(scheme))
            .frame(height: LedgerMetrics.hairline)
    }
}

/// A plain bordered button. One filled primary per screen; everything else is this.
struct LedgerButton: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    var isPrimary: Bool = false
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(LedgerType.label(12, .medium))
                .foregroundStyle(isPrimary ? LedgerPalette.background(scheme) : LedgerPalette.text(scheme))
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: LedgerMetrics.radiusControl, style: .continuous)
                        .fill(isPrimary ? LedgerPalette.text(scheme) : (hovered ? LedgerPalette.surfaceRaised(scheme) : LedgerPalette.surface(scheme)))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LedgerMetrics.radiusControl, style: .continuous)
                        .stroke(LedgerPalette.borderStrong(scheme), lineWidth: LedgerMetrics.hairline)
                )
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
    }
}


/// Headless (ImageRenderer) mode: ScrollView does not lay out its children under ImageRenderer,
/// so the debug renderer swaps the scroll containers for plain stacks. Never set in the app.
private struct LedgerHeadlessKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    var ledgerHeadless: Bool {
        get { self[LedgerHeadlessKey.self] }
        set { self[LedgerHeadlessKey.self] = newValue }
    }
}
