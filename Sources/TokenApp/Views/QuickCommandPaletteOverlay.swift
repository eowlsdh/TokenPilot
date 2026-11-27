import SwiftUI
import TokenCore

/// Raycast-inspired floating Obsidian Glass command switcher (`⌘K`).
struct QuickCommandPaletteOverlay: View {
    @ObservedObject var model: TokenPilotViewModel
    @Binding var showingShareCardPreview: Bool

    @State private var query = ""
    @State private var selectedIndex = 0
    @FocusState private var isSearchFocused: Bool
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.tokenPilotSemanticPalette) private var palette

    private var filteredCommands: [QuickCommandItem] {
        QuickCommandService.filter(
            query: query,
            localizedTitle: { model.t($0) },
            localizedSubtitle: { model.t($0) }
        )
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(colorScheme == .dark ? 0.48 : 0.24)
                .ignoresSafeArea()
                .onTapGesture {
                    dismiss()
                }
                .accessibilityHidden(true)

            GlassCard(
                padding: 12,
                surface: .cardElevated,
                cornerRadius: TokenPilotDesign.Radius.lg,
                accentGlow: palette.status(.goal)
            ) {
                VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.md) {
                    searchHeader
                    TokenPilotSeparator()
                    commandList
                }
            }
            .padding(.top, 54)
            .padding(.horizontal, 16)
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.55 : 0.16), radius: 24, y: 12)
        }
        .onAppear {
            selectedIndex = 0
            isSearchFocused = true
        }
        .onChange(of: query) { _, _ in
            selectedIndex = 0
        }
        .onKeyPress(.escape) {
            dismiss()
            return .handled
        }
        .onKeyPress(.downArrow) {
            moveSelection(delta: 1)
            return .handled
        }
        .onKeyPress(.upArrow) {
            moveSelection(delta: -1)
            return .handled
        }
        .onKeyPress(.return) {
            executeSelected()
            return .handled
        }
    }

    private var searchHeader: some View {
        HStack(spacing: TokenPilotDesign.Spacing.sm) {
            Image(systemName: "magnifyingglass")
                .font(TokenPilotDesign.Typography.glyph)
                .foregroundStyle(palette.status(.goal))
                .accessibilityHidden(true)

            TextField(model.t("Type a command…"), text: $query)
                .textFieldStyle(.plain)
                .font(TokenPilotDesign.Typography.cardTitle)
                .foregroundStyle(palette.text(.primary))
                .focused($isSearchFocused)
                .onSubmit {
                    executeSelected()
                }

            Button(action: dismiss) {
                Text("ESC")
                    .font(TokenPilotDesign.Typography.cockpitTag)
                    .foregroundStyle(palette.text(.tertiary))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(palette.surface(.chip), in: Capsule())
                    .overlay(Capsule().stroke(palette.borderColor(), lineWidth: 0.75))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.t("Close commands"))
        }
    }

    @ViewBuilder
    private var commandList: some View {
        let commands = filteredCommands
        if commands.isEmpty {
            EmptyInlineState(text: model.t("No matching commands"))
                .padding(.vertical, 8)
        } else {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4) {
                    ForEach(Array(commands.enumerated()), id: \.element.id) { index, item in
                        commandRow(item, isSelected: index == selectedIndex) {
                            execute(item)
                        }
                    }
                }
            }
            .frame(maxHeight: 280)
        }
    }

    private func commandRow(
        _ item: QuickCommandItem,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: TokenPilotDesign.Spacing.md) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(
                            isSelected
                                ? palette.status(.goal).opacity(colorScheme == .dark ? 0.24 : 0.16)
                                : palette.surface(.chip)
                        )
                        .frame(width: 28, height: 28)

                    Image(systemName: item.systemImage)
                        .font(TokenPilotDesign.Typography.captionStrong)
                        .foregroundStyle(isSelected ? palette.status(.goal) : palette.text(.secondary))
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 1) {
                    Text(model.t(item.titleKey))
                        .font(TokenPilotDesign.Typography.label.weight(.semibold))
                        .foregroundStyle(palette.text(.primary))
                        .lineLimit(1)

                    Text(model.t(item.subtitleKey))
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(palette.text(.secondary))
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                if let shortcut = item.shortcutHint, !shortcut.isEmpty {
                    Text(shortcut)
                        .font(TokenPilotDesign.Typography.cockpitTag)
                        .foregroundStyle(isSelected ? palette.status(.goal) : palette.text(.tertiary))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.05))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(palette.borderColor(), lineWidth: 0.75)
                        )
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        isSelected
                            ? (colorScheme == .dark ? Color.white.opacity(0.08) : palette.status(.goal).opacity(0.08))
                            : Color.clear
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(
                        isSelected ? palette.status(.goal).opacity(0.45) : Color.clear,
                        lineWidth: 0.75
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func moveSelection(delta: Int) {
        let count = filteredCommands.count
        guard count > 0 else { return }
        selectedIndex = (selectedIndex + delta + count) % count
    }

    private func executeSelected() {
        let commands = filteredCommands
        guard !commands.isEmpty else { return }
        let safeIndex = min(max(selectedIndex, 0), commands.count - 1)
        execute(commands[safeIndex])
    }

    private func execute(_ item: QuickCommandItem) {
        dismiss()
        switch item.id {
        case .refreshAll:
            Task { await model.refresh(reason: .manual) }
        case .toggleFloatingHUD:
            model.toggleFloatingHUD()
        case .copySummary:
            model.copyUsageSummaryToPasteboard()
        case .openShareCard:
            showingShareCardPreview = true
        case .togglePin:
            model.isPopoverPinned.toggle()
        case .toggleAlertSnooze:
            if model.isAlertsSnoozed {
                model.resumeAlerts()
            } else {
                model.snoozeAlerts(forHours: 1)
            }
        case .openSettingsWindow:
            model.onOpenSettingsWindow?()
        case .switchToOverview:
            model.selectedScreen = .overview
        case .switchToHistory:
            model.selectedScreen = .history
        case .switchToSettings:
            model.selectedScreen = .settings
        case .togglePercentDisplay:
            model.toggleCapacityPercentDisplay()
        case .periodToday:
            model.selectedHistoryPeriod = .today
            model.selectedScreen = .history
        case .periodLast7Days:
            model.selectedHistoryPeriod = .last7Days
            model.selectedScreen = .history
        case .periodThisMonth:
            model.selectedHistoryPeriod = .thisMonth
            model.selectedScreen = .history
        }
    }

    private func dismiss() {
        model.isCommandPalettePresented = false
    }
}
