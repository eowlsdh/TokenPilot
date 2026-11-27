import SwiftUI
import TokenCore

enum SettingsWindowCategory: String, CaseIterable, Identifiable {
    case overview
    case sources
    case alerts
    case general
    case privacy

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .overview: return "Settings overview"
        case .sources: return "Source health"
        case .alerts: return "Notifications"
        case .general: return "General"
        case .privacy: return "Privacy"
        }
    }

    var systemImage: String {
        switch self {
        case .overview: return "slider.horizontal.3"
        case .sources: return "stethoscope"
        case .alerts: return "bell.badge"
        case .general: return "gearshape"
        case .privacy: return "lock.shield"
        }
    }
}

/// Two-pane native macOS Settings shell wrapping the standalone Preferences window.
struct SettingsSidebarWindow<DetailContent: View>: View {
    @ObservedObject var model: TokenPilotViewModel
    let attentionCount: Int
    let hasEffectiveAlerts: Bool
    @ViewBuilder let detail: (SettingsWindowCategory) -> DetailContent

    @State private var selectedCategory: SettingsWindowCategory = .overview
    @State private var hoveredCategory: SettingsWindowCategory?
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            sidebarPane
                .frame(width: 204)

            Rectangle()
                .fill(palette.separatorColor)
                .frame(width: 0.8)

            detailPane
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 660, minHeight: 520)
        .onAppear {
            if model.pendingSettingsCard == "diagnostics" {
                selectedCategory = .sources
            }
        }
    }

    private var sidebarPane: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                TokenPilotBrandMark()
                    .frame(width: 26, height: 26)

                VStack(alignment: .leading, spacing: 2) {
                    Text(model.t("TokenPilot"))
                        .font(TokenPilotDesign.Typography.sectionTitle)
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    CockpitFreshnessPill(
                        label: model.t(model.dataSourceMode.displayLabel),
                        role: freshnessRole,
                        isLive: model.dataSourceMode == .live
                    )
                }

                Spacer(minLength: 0)
            }
            .padding(.bottom, TokenPilotDesign.Spacing.xs)

            VStack(spacing: TokenPilotDesign.Spacing.xs) {
                ForEach(SettingsWindowCategory.allCases) { category in
                    sidebarItem(category)
                }
            }

            Spacer(minLength: 0)

            CockpitActionButton(
                title: model.t("Auto-detect sources"),
                systemImage: "sparkle.magnifyingglass",
                tint: palette.status(.calm),
                isProminent: true,
                action: { Task { await model.checkAllConnections() } }
            )
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(TokenPilotDesign.Spacing.lg)
        .background(palette.surface(.cardMuted).opacity(0.65))
    }

    private func sidebarItem(_ category: SettingsWindowCategory) -> some View {
        let isSelected = selectedCategory == category
        let isHovered = hoveredCategory == category

        return Button {
            selectedCategory = category
        } label: {
            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                Image(systemName: category.systemImage)
                    .font(TokenPilotDesign.Typography.captionStrong)
                    .foregroundStyle(isSelected ? palette.status(.goal) : palette.text(.secondary))
                    .frame(width: 18)
                    .accessibilityHidden(true)

                Text(model.t(category.titleKey))
                    .font(TokenPilotDesign.Typography.label.weight(isSelected ? .semibold : .medium))
                    .foregroundStyle(isSelected || isHovered ? palette.text(.primary) : palette.text(.secondary))
                    .lineLimit(1)

                Spacer(minLength: 0)

                if category == .sources, attentionCount > 0 {
                    Text("\(attentionCount)")
                        .font(TokenPilotDesign.Typography.micro)
                        .monospacedDigit()
                        .foregroundStyle(palette.status(.warning))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(Capsule().fill(palette.status(.warning).opacity(0.16)))
                } else if category == .alerts {
                    Circle()
                        .fill(hasEffectiveAlerts ? palette.status(.calm) : palette.text(.tertiary))
                        .frame(width: 6, height: 6)
                }
            }
            .padding(.horizontal, TokenPilotDesign.Spacing.md)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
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
                        .fill(palette.surface(.chip).opacity(0.6))
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous))
        }
        .buttonStyle(.plain)
        .focusable()
        .onHover { hovering in
            hoveredCategory = hovering ? category : (hoveredCategory == category ? nil : hoveredCategory)
        }
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var detailPane: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
            if let message = model.bannerMessage {
                HStack(spacing: TokenPilotDesign.Spacing.sm) {
                    Image(systemName: model.bannerIsProblem ? "exclamationmark.triangle.fill" : "info.circle")
                        .foregroundStyle(model.bannerIsProblem ? palette.status(.warning) : palette.text(.secondary))
                    Text(message)
                        .font(TokenPilotDesign.Typography.caption)
                        .foregroundStyle(palette.text(.primary))
                    Spacer(minLength: 8)
                    Button(model.t("Dismiss")) { model.bannerMessage = nil }
                        .buttonStyle(.plain)
                        .font(TokenPilotDesign.Typography.caption)
                }
                .padding(.horizontal, TokenPilotDesign.Spacing.md)
                .padding(.vertical, TokenPilotDesign.Spacing.sm)
                .glassSurface(cornerRadius: TokenPilotDesign.Radius.md, surface: .cardMuted)
            }

            detail(selectedCategory)
        }
        .padding(TokenPilotDesign.Spacing.xl)
    }

    private var freshnessRole: TokenPilotDesign.StatusRole {
        switch model.dataSourceMode {
        case .live: return .calm
        case .stale, .mock, .experimental: return .warning
        case .local, .manual, .compatibilityBridge: return .goal
        case .disconnected: return .neutral
        }
    }
}
