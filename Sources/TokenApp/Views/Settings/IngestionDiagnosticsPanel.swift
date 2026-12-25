import SwiftUI
import TokenCore

/// Live Precision Cockpit diagnostics matrix displaying per-provider freshness, quota provenance,
/// token ledger attribution, and redacted recovery hints from `IngestionDiagnosticsService`.
struct IngestionDiagnosticsPanel: View {
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.tokenPilotSemanticPalette) private var palette

    private var enabledItems: [ProviderIngestionDiagnostic] {
        model.ingestionDiagnostics.filter(\.isEnabled)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
            HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.sm) {
                Label(model.t("Live pipeline"), systemImage: "waveform.path.ecg")
                    .font(TokenPilotDesign.Typography.captionStrong)
                    .foregroundStyle(palette.text(.primary))
                    .lineLimit(1)

                Spacer(minLength: 0)

                CockpitActionButton(
                    title: model.t("Copy diagnostics"),
                    systemImage: "doc.on.doc",
                    action: { model.copyIngestionDiagnosticsReport() }
                )
            }

            if enabledItems.isEmpty {
                EmptyInlineState(text: model.t("No data captured yet"))
            } else {
                VStack(spacing: TokenPilotDesign.Spacing.sm) {
                    ForEach(enabledItems, id: \.provider) { item in
                        diagnosticCard(item)
                    }
                }
            }
        }
    }

    private func diagnosticCard(_ item: ProviderIngestionDiagnostic) -> some View {
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.xs) {
            HStack(alignment: .center, spacing: TokenPilotDesign.Spacing.sm) {
                ProviderSignatureMark(provider: item.provider, size: 18)

                Text(model.providerDisplayName(item.provider))
                    .font(TokenPilotDesign.Typography.captionStrong)
                    .foregroundStyle(palette.text(.primary))
                    .lineLimit(1)

                Spacer(minLength: 0)

                CockpitFreshnessPill(
                    label: freshnessLabel(item.freshness),
                    role: freshnessRole(item.freshness),
                    isLive: item.freshness == .live
                )
            }

            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                telemetryCell(
                    label: model.t("Quota"),
                    value: quotaValueText(item),
                    accent: item.hasQuotaWindow ? palette.status(.calm) : palette.text(.secondary)
                )

                Rectangle()
                    .fill(palette.separatorColor)
                    .frame(width: 0.8)
                    .padding(.vertical, 2)

                telemetryCell(
                    label: model.t("Tokens"),
                    value: tokenValueText(item),
                    accent: item.todayTokens > 0 || item.retainedEventCount > 0 ? palette.text(.primary) : palette.text(.secondary)
                )
            }
            .padding(.horizontal, TokenPilotDesign.Spacing.sm)
            .padding(.vertical, TokenPilotDesign.Spacing.xs)
            .background(
                RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous)
                    .fill(palette.surface(.card))
            )
            .overlay(
                RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.sm, style: .continuous)
                    .stroke(palette.borderColor(), lineWidth: palette.borderWidth())
            )

            if let hint = item.recoveryHint, !hint.isEmpty, item.freshness != .live {
                HStack(alignment: .top, spacing: 5) {
                    Image(systemName: "arrow.turn.down.right")
                        .font(TokenPilotDesign.Typography.micro)
                        .foregroundStyle(palette.status(.warning))
                        .padding(.top, 1)
                        .accessibilityHidden(true)

                    Text(hint)
                        .font(TokenPilotDesign.Typography.explanation)
                        .foregroundStyle(palette.text(.secondary))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(TokenPilotDesign.Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.md, style: .continuous)
                .fill(palette.surface(.cardMuted))
        )
        .overlay(
            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.md, style: .continuous)
                .stroke(palette.borderColor(), lineWidth: palette.borderWidth())
        )
    }

    private func telemetryCell(label: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(TokenPilotDesign.Typography.micro)
                .foregroundStyle(palette.text(.tertiary))
                .lineLimit(1)

            Text(value)
                .font(TokenPilotDesign.Typography.metricSmall)
                .monospacedDigit()
                .foregroundStyle(accent)
                .lineLimit(1)
                .truncationMode(.middle)
                .minimumScaleFactor(0.78)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func quotaValueText(_ item: ProviderIngestionDiagnostic) -> String {
        if let used = item.primaryUsedPercent {
            return "\(used)% · \(item.quotaSource)"
        }
        return item.quotaSource
    }

    private func tokenValueText(_ item: ProviderIngestionDiagnostic) -> String {
        if item.todayTokens > 0 || item.retainedEventCount > 0 {
            return "\(TokenPilotFormatters.compactNumber(item.todayTokens)) (\(item.retainedEventCount)) · \(item.tokenSource)"
        }
        return item.tokenSource
    }

    private func freshnessLabel(_ state: ProviderFreshnessState) -> String {
        switch state {
        case .live: return model.t("LIVE")
        case .idleValid: return model.t("Idle")
        case .stale: return model.t("STALE")
        case .disconnected: return model.t("Disconnected")
        }
    }

    private func freshnessRole(_ state: ProviderFreshnessState) -> TokenPilotDesign.StatusRole {
        switch state {
        case .live: return .calm
        case .idleValid: return .trust
        case .stale: return .warning
        case .disconnected: return .neutral
        }
    }
}

/// Dual-mode 1-click bridge installer and script copy card for Claude Code and Antigravity CLI.
struct StatuslineBridgeInstallCard: View {
    let target: StatuslineBridgeTarget
    let snippet: String
    @ObservedObject var model: TokenPilotViewModel
    @Environment(\.tokenPilotSemanticPalette) private var palette

    var body: some View {
        let status = model.statuslineBridgeStatus(for: target)
        VStack(alignment: .leading, spacing: TokenPilotDesign.Spacing.sm) {
            HStack(spacing: TokenPilotDesign.Spacing.sm) {
                StatusBadge(
                    label: statusLabel(status),
                    color: statusColor(status),
                    systemImage: statusIcon(status)
                )
                Spacer(minLength: 0)
            }

            if model.isSandboxedRuntime {
                Text(model.t("1-click install is unavailable in the sandboxed App Store build. Copy and run the setup script in Terminal."))
                    .font(TokenPilotDesign.Typography.explanation)
                    .foregroundStyle(palette.text(.secondary))
                    .fixedSize(horizontal: false, vertical: true)

                CockpitActionButton(
                    title: model.t("Copy Setup Script"),
                    systemImage: "doc.on.doc",
                    tint: palette.status(.goal),
                    isProminent: true,
                    action: { target == .claude ? model.copyClaudeSetup(script: snippet) : model.copyToClipboard(snippet) }
                )
            } else {
                HStack(spacing: TokenPilotDesign.Spacing.sm) {
                    CockpitActionButton(
                        title: status == .notInstalled ? model.t("Install Bridge") : model.t("Reinstall Bridge"),
                        systemImage: "bolt.shield",
                        tint: palette.status(.calm),
                        isProminent: true,
                        action: { model.installStatuslineBridge(for: target) }
                    )

                    CockpitActionButton(
                        title: model.t("Copy Setup Script"),
                        systemImage: "doc.on.doc",
                        action: { model.copyToClipboard(snippet) }
                    )
                }
            }
        }
        .padding(TokenPilotDesign.Spacing.sm)
        .background(
            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.md, style: .continuous)
                .fill(palette.surface(.cardMuted))
        )
        .overlay(
            RoundedRectangle(cornerRadius: TokenPilotDesign.Radius.md, style: .continuous)
                .stroke(palette.borderColor(), lineWidth: palette.borderWidth())
        )
    }

    private func statusLabel(_ status: StatuslineBridgeStatus) -> String {
        switch status {
        case .installed: return model.t("Bridge installed")
        case .installedChained: return model.t("Bridge chained")
        case .notInstalled: return model.t("Not installed")
        case .sandboxRestricted: return model.t("Sandbox restricted")
        }
    }

    private func statusColor(_ status: StatuslineBridgeStatus) -> Color {
        switch status {
        case .installed, .installedChained: return palette.status(.calm)
        case .notInstalled: return palette.text(.secondary)
        case .sandboxRestricted: return palette.status(.warning)
        }
    }

    private func statusIcon(_ status: StatuslineBridgeStatus) -> String {
        switch status {
        case .installed, .installedChained: return "checkmark.shield.fill"
        case .notInstalled: return "bolt.slash"
        case .sandboxRestricted: return "lock.shield"
        }
    }
}
