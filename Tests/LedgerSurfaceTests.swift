import XCTest
@testable import TokenCore

/// The app target cannot be linked from here, so these read its source. They cover wiring that has
/// already gone missing once: a view that compiles and is never shown.
final class LedgerSurfaceTests: XCTestCase {
    private struct UnbalancedBraces: Error {
        let after: String
    }

    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent("Sources/TokenApp/\(path)"), encoding: .utf8)
    }

    /// The text from `start` through the brace that closes the first block after it.
    private func block(_ start: String, in source: String) throws -> String {
        let from = try XCTUnwrap(source.range(of: start), "\(start) is gone")
        var depth = 0
        for index in source[from.upperBound...].indices {
            switch source[index] {
            case "{": depth += 1
            case "}":
                depth -= 1
                if depth == 0 { return String(source[from.lowerBound...index]) }
            default: break
            }
        }
        throw UnbalancedBraces(after: start)
    }

    /// Saving a key, testing an alert and a shortcut that is already taken all answer through
    /// `bannerMessage`. The new windows did not draw it, so every one of those buttons looked dead.
    func testEveryWindowRootDrawsTheBanner() throws {
        let popover = try block("struct LedgerRootView: View", in: source("Ledger/LedgerBoardView.swift"))
        XCTAssertTrue(try block("var body: some View", in: popover).contains("LedgerBanner(model: model)"))

        let inspector = try block("struct LedgerInspectorView: View", in: source("Ledger/LedgerInspector.swift"))
        XCTAssertTrue(try block("var body: some View", in: inspector).contains("LedgerBanner(model: model)"))

        let app = try source("TokenMonitorApp.swift")
        XCTAssertTrue(try block("private func openLegacyHistoryWindow()", in: app).contains("LegacyHistoryRoot(model: model)"))
        let history = try block("private struct LegacyHistoryRoot: View", in: app)
        XCTAssertTrue(history.contains("LedgerBanner(model: model)"))
        // The window is kept, so a language read once when it opened would never change.
        XCTAssertTrue(history.contains("@ObservedObject var model"))
        XCTAssertTrue(history.contains(".environment(\\.tokenPilotLanguage, model.settings.localization.language)"))
    }

    func testWindowsOpenDeterministically() throws {
        let app = try source("TokenMonitorApp.swift")

        // `onAppear` runs the first time a popover is shown and never again, so every later opening
        // skipped the check and showed whatever the last timer had left.
        XCTAssertTrue(
            try block("func togglePopover(using button: NSStatusBarButton)", in: app)
                .contains("Task { await self.model.refreshAfterPopoverOpen() }")
        )
        XCTAssertFalse(try block("private func configurePopover()", in: app).contains(".onAppear"))

        // A new content controller resets the window to its smallest size and drops half-typed text.
        let inspector = try block("func openLedgerInspector(_ tab: LedgerInspectorTab)", in: app)
        XCTAssertTrue(inspector.contains("inspectorSelection.open(tab)"))
        XCTAssertEqual(inspector.components(separatedBy: "NSHostingController(").count - 1, 1)
        XCTAssertFalse(inspector.contains("window.contentViewController ="))

        // Left alone, ⌘, opens the empty `Settings` scene that SwiftUI requires.
        let scenes = try block("struct TokenMonitorApp: App", in: app)
        XCTAssertTrue(try block("CommandGroup(replacing: .appSettings)", in: scenes).contains("openLedgerInspector(.general)"))
    }

    /// The Inspector saves every key through one pair of functions, and DeepSeek fell through them: the
    /// key reached Keychain while the card went on asking for it and offered no way to delete it.
    func testDeepSeekKeysTakeTheirOwnPath() throws {
        let model = try source("ViewModels/TokenPilotViewModel.swift")
        let save = try block("func saveAPIKey(for provider: Provider)", in: model)
        let delete = try block("func deleteAPIKey(for provider: Provider)", in: model)
        XCTAssertTrue(save.contains("guard provider != .deepseek else { return saveDeepSeekAPIKey() }"))
        XCTAssertTrue(delete.contains("guard provider != .deepseek else { return deleteDeepSeekAPIKey() }"))
        // The other three left the card saying "API key required" until the next check.
        XCTAssertTrue(save.contains("credentialChanged(for: provider)"))
        XCTAssertTrue(delete.contains("credentialChanged(for: provider)"))

        // Everything that shows a connection reads it together with the last refresh, which is the
        // only thing that knows a saved key could not be read.
        XCTAssertTrue(
            try block("private func currentSource(_ provider: Provider)", in: model)
                .contains("dataSources[provider]?.reflecting(capacityRefreshErrors)")
        )
        for reader in ["func sourceStatusText(_ provider: Provider)", "func sourceStatusColor(_ provider: Provider)", "func providerDiagnostic(for provider: Provider)"] {
            let body = try block(reader, in: model)
            XCTAssertTrue(body.contains("currentSource(provider)"), reader)
            XCTAssertFalse(body.contains("dataSources[provider]"), reader)
        }
        XCTAssertTrue(
            try block("func checkConnection(_ provider: Provider) async", in: model)
                .contains("bannerMessage = \"\\(t(provider.displayName)): \\(sourceStatusText(provider))\"")
        )
    }

    func testACheckReportsItsOwnRefresh() throws {
        let model = try source("ViewModels/TokenPilotViewModel.swift")
        let check = try block("func checkConnection(_ provider: Provider) async", in: model)
        XCTAssertEqual(check.components(separatedBy: "await refresh(reason: .manual, waiting: true)").count - 1, 2)
        XCTAssertFalse(check.contains("await refresh(reason: .manual)"))

        // These read a key, not a folder, so "Detected · Local source" was never true of them.
        XCTAssertTrue(
            try block("func sourceDetailText(_ provider: Provider)", in: model)
                .contains("if [.minimax, .zai, .openrouter].contains(provider)")
        )
    }

    /// ⌘R and ⌘, need a button to hang on. An empty one still draws its bezel: a grey pill in the
    /// middle of the board that refreshed when clicked.
    func testShortcutButtonsAreInvisible() throws {
        let shortcuts = try block("private var hiddenShortcuts: some View", in: source("Ledger/LedgerBoardView.swift"))
        XCTAssertTrue(shortcuts.contains(".frame(width: 0, height: 0)"))
        XCTAssertTrue(shortcuts.contains(".hidden()"))
        XCTAssertTrue(shortcuts.contains(".keyboardShortcut(\"r\", modifiers: .command)"))
        XCTAssertTrue(shortcuts.contains(".keyboardShortcut(\",\", modifiers: .command)"))
    }

    func testTheBannerTellsProblemsApartAndCanBeClosed() throws {
        let banner = try block("struct LedgerBanner: View", in: source("Ledger/LedgerTokens.swift"))
        XCTAssertTrue(banner.contains("model.bannerIsProblem"))
        XCTAssertTrue(banner.contains("model.bannerMessage = nil"))
        XCTAssertTrue(banner.contains(".lineLimit("), "the popover is a fixed height; a long message must not push the board out")
        XCTAssertTrue(banner.contains(".help(message)"), "what the limit cuts off is still readable")
        XCTAssertTrue(banner.contains("AccessibilityNotification.Announcement"))
    }

    /// Which windows an opened row covers is decided and tested in `LedgerProvider.details`.
    func testTheOpenedRowDrawsEveryWindowAndTheError() throws {
        let row = try block("struct LedgerProviderRow", in: source("Ledger/LedgerBoardView.swift"))
        XCTAssertTrue(row.contains("provider.details(binding: binding, now: now)"))
        XCTAssertTrue(row.contains("provider.errorBesideValue"))
        XCTAssertFalse(row.contains("percentWindows.dropFirst()"))
        XCTAssertFalse(row.contains("worst.unusedHint"))
    }

    /// History lives in its own window now, where changing the popover's old tab shows nothing.
    func testHistoryActionsOpenAWindow() throws {
        let model = try source("ViewModels/TokenPilotViewModel.swift")
        let open = try block("func openLegacySettings()", in: model)
        XCTAssertTrue(open.contains("selectedScreen = .settings"))
        XCTAssertTrue(open.contains("onOpenLegacySettings?()"))
        XCTAssertTrue(try block("func openProviderDiagnostics()", in: model).contains("openLegacySettings()"))

        let action = try block("private func performAction(for item: CapacityDisplayItem)", in: source("Views/HistoryScreen.swift"))
        XCTAssertTrue(action.contains("case .openProviderDiagnostics, .reviewSource:\n            model.openProviderDiagnostics()"))
        XCTAssertTrue(action.contains("model.openLegacySettings()"))
        XCTAssertFalse(action.contains("selectedScreen"))

        // The settings window outlives being closed, so it has to notice a request while it exists.
        XCTAssertTrue(try source("Views/Settings/SettingsSidebarWindow.swift").contains(".onChange(of: model.pendingSettingsCard, initial: true)"))
        XCTAssertTrue(try source("Views/SettingsScreen.swift").contains(".onChange(of: model.pendingSettingsCard) { showPendingCard() }"))
    }

    /// Only the old settings asked macOS for permission, so someone who never opened them had alerts
    /// switched on and never got one.
    func testAlertsPanelCanRequestNotificationPermission() throws {
        let page = try block("struct LedgerAlertsPage", in: source("Ledger/LedgerInspectorPanels.swift"))
        let row = try block("private var permissionRow", in: page)
        XCTAssertTrue(page.contains("if model.settings.globalNotificationsEnabled && model.settings.macOSNotificationsEnabled {"))
        XCTAssertTrue(row.contains("case .notRequested, .unknown:"))
        XCTAssertTrue(row.contains("await model.requestNotificationPermission()"))
        XCTAssertTrue(row.contains("case .denied:"))
        XCTAssertTrue(row.contains("alerts.permission.deniedHint"))
        XCTAssertTrue(row.contains("case .granted:"))

        // Changed in System Settings while the app runs, so asking once at launch is not enough.
        XCTAssertTrue(page.contains(".task { await model.updatePermissionStatus() }"))
        XCTAssertTrue(page.contains("NSApplication.didBecomeActiveNotification"))

        for language in [TokenPilotLanguage.ko, .en] {
            for key in ["alerts.permission", "alerts.permission.request", "alerts.permission.requestHint", "alerts.permission.granted", "alerts.permission.denied", "alerts.permission.deniedHint"] {
                XCTAssertNotEqual(LedgerL10n.text(key, language), key)
            }
        }
    }

    func testTheProviderListIsATable() throws {
        let board = try source("Ledger/LedgerBoardView.swift")
        let list = try block("private func providerSection(", in: board)
        XCTAssertFalse(list.contains("LedgerPanel"), "rows are divided by hairlines, not boxed")
        let provider = try block("struct LedgerProviderRow", in: board)
        let row = try block("private var row: some View", in: provider)
        XCTAssertTrue(row.contains(".frame(minHeight: LedgerMetrics.rowHeight)"))
        XCTAssertTrue(row.contains("provider.rowWindows"))
        XCTAssertTrue(row.contains("caption"))
        XCTAssertTrue(try block("private var caption: some View", in: provider).contains("provider.rowCaption(language: language, now: now)"))
        XCTAssertTrue(try block("struct LedgerWindowCell", in: board).contains(".frame(width: LedgerMetrics.cellWidth"), "columns line up only if every cell is as wide")
    }

    /// Every section and every provider sat in the same rounded box, whatever was in it.
    func testTheInspectorIsAFormNotCards() throws {
        let inspector = try source("Ledger/LedgerInspector.swift")
        let panels = try source("Ledger/LedgerInspectorPanels.swift")
        for file in [try source("Ledger/LedgerTokens.swift"), try source("Ledger/LedgerBoardView.swift"), inspector, panels] {
            XCTAssertFalse(file.contains("LedgerPanel"))
        }
        // Across a wide window a label and its switch end up too far apart to read as one line.
        XCTAssertTrue(try block("private var page: some View", in: inspector).contains(".frame(maxWidth: LedgerMetrics.formWidth"))

        let sidebar = try block("private var sidebar: some View", in: inspector)
        XCTAssertFalse(sidebar.contains("appMark"))
        let item = try block("private func sidebarItem(", in: inspector)
        XCTAssertFalse(item.contains(".frame(width: 2,"), "a selected row is a filled row, not one with a coloured edge")
        XCTAssertTrue(item.contains(".accessibilityAddTraits(selected ? .isSelected : [])"))

        // A heading that repeats its only row says nothing.
        for key in ["menubar.primary", "menubar.hotkey", "tab.general"] {
            for file in [inspector, panels] {
                XCTAssertFalse(file.contains("LedgerFormSection(title: LedgerL10n.text(\"\(key)\", language))"), key)
            }
        }
    }

    /// Hand-drawn switches and segments ignore the accent colour, focus ring and keyboard that macOS gives
    /// for free. Only the PNG renderer, which cannot draw AppKit controls, still needs them.
    func testControlsAreNativeOutsideHeadlessRenders() throws {
        let tokens = try source("Ledger/LedgerTokens.swift")
        let inspector = try source("Ledger/LedgerInspector.swift")
        for (name, file, native) in [
            ("struct LedgerSwitch: View", tokens, ".toggleStyle(.switch)"),
            ("struct LedgerMenuPicker<Value: Hashable>: View", tokens, ".pickerStyle(.menu)"),
            ("struct LedgerButton: View", tokens, "Button(title, action: action)\n                .keyboardShortcut("),
            ("struct LedgerTextField: View", tokens, ".textFieldStyle(.roundedBorder)"),
            ("struct LedgerChoiceRow: View", inspector, ".pickerStyle(.segmented)")
        ] {
            let control = try block(name, in: file)
            XCTAssertTrue(control.contains("@Environment(\\.ledgerHeadless) private var headless"), name)
            XCTAssertTrue(control.contains("if headless {"), name)
            XCTAssertTrue(control.contains(native), name)
        }

        // The PNGs no longer show what ships, so the Inspector can also be drawn in a real window.
        XCTAssertTrue(try source("TokenMonitorApp.swift").contains("TOKENPILOT_DEBUG_INSPECTOR_TAB"))
    }

    /// With one or two providers the fixed 600-point popover was half empty.
    func testThePopoverFitsItsContent() throws {
        let board = try source("Ledger/LedgerBoardView.swift")
        let root = try block("struct LedgerRootView", in: board)
        XCTAssertTrue(root.contains("maxHeight: headless ? nil : LedgerMetrics.popoverHeight"))
        XCTAssertFalse(root.contains("height: LedgerMetrics.popoverHeight"), "600 is the most it grows to, not what it always is")
        let content = try block("private var content: some View", in: board)
        XCTAssertTrue(content.contains("ViewThatFits(in: .vertical)"), "short content is laid out as is, long content scrolls")
        XCTAssertFalse(try block("private var setup: some View", in: board).contains("Spacer()"))

        let popover = try block("private func configurePopover()", in: try source("TokenMonitorApp.swift"))
        XCTAssertTrue(popover.contains("sizingOptions = [.preferredContentSize]"))
        XCTAssertFalse(popover.contains("popover.contentSize ="), "a fixed size would win over the content")
    }

    func testPanelsHaveNoHardcodedEnglish() throws {
        let panels = try source("Ledger/LedgerInspectorPanels.swift")
        for text in ["Test", "Bot token", "Chat ID", "Find chat ID", "Webhook URL", "Shortcut"] {
            XCTAssertFalse(panels.contains("\"\(text)\""), text)
        }
        let bars = try block("struct LedgerDailyBars", in: try source("Ledger/LedgerInspector.swift"))
        XCTAssertTrue(bars.contains("LocalizedDateLabels.weekday(englishAbbreviation: bar.dayLabel, language: language)"))
    }

    /// A switch whose label is empty is announced as "switch, on" and nothing else.
    func testSwitchesRequireALabel() throws {
        let tokens = try source("Ledger/LedgerTokens.swift")
        let inspector = try source("Ledger/LedgerInspector.swift")
        for (name, file, control) in [("LedgerSwitch", tokens, "Toggle(label,"), ("LedgerMenuPicker", tokens, "Picker(label,"), ("LedgerChoiceRow", inspector, "Picker(label,")] {
            let view = try block("struct \(name)", in: file)
            XCTAssertTrue(view.contains("    let label: String\n"), "\(name) must not have a default label")
            XCTAssertTrue(view.contains(control), name)
        }
        for path in ["LedgerTokens", "LedgerInspector", "LedgerInspectorPanels", "LedgerBoardView"] {
            let file = try source("Ledger/\(path).swift")
            for unlabelled in ["help ?? \"\"", "Toggle(\"\"", "Picker(\"\"", "label: \"\""] {
                XCTAssertFalse(file.contains(unlabelled), "\(path): \(unlabelled)")
            }
        }

        // The hero and the closed row are one stop each, and TokenCore writes what they say.
        let board = try source("Ledger/LedgerBoardView.swift")
        XCTAssertTrue(try block("struct LedgerHero", in: board).contains(".accessibilityLabel(window.accessibilityLabel("))
        XCTAssertTrue(try block("struct LedgerProviderRow", in: board).contains(".accessibilityLabel(provider.accessibilityLabel("))
        let chip = try block("private func thresholdChip", in: try source("Ledger/LedgerInspectorPanels.swift"))
        XCTAssertTrue(chip.contains(".accessibilityAddTraits(active ? .isSelected : [])"), "a chosen threshold differs only by its fill")
    }

    func testInspectorExposesSampleDataAndCoverage() throws {
        let inspector = try source("Ledger/LedgerInspector.swift")
        let privacy = try block("struct LedgerPrivacyPage", in: inspector)
        XCTAssertTrue(privacy.contains("model.settings.showMockDataWhenDisconnected"))
        let usage = try block("struct LedgerUsagePage", in: inspector)
        XCTAssertTrue(usage.contains("model.historyCoverageStart"))
        XCTAssertTrue(usage.contains("usage.coverage"))
        XCTAssertTrue(usage.contains("if model.dataSourceMode == .mock"), "sample totals must never look like recorded usage")

        let model = try source("ViewModels/TokenPilotViewModel.swift")
        for check in ["private func checkBudgetAlerts()", "private func checkMilestoneNotifications()"] {
            XCTAssertTrue(try block(check, in: model).contains("guard dataSourceMode != .mock"), "\(check) must not fire on sample values")
        }

        let header = try block("private var header: some View", in: try source("Ledger/LedgerBoardView.swift"))
        XCTAssertTrue(header.contains("if model.dataSourceMode == .mock"), "sample values must never look real")
        XCTAssertTrue(header.contains("\"MOCK\""))
    }

    /// The Inspector's one switch used to set one of the two flags delivery checks. A test message went
    /// out, and no alert ever did.
    func testTurningOnAChannelInTheInspectorIsEnoughForDelivery() throws {
        var settings = AppSettings()
        settings.globalNotificationsEnabled = true
        settings.telegram.chatID = "12345"
        let routing = CapacityAlertRouting(macOS: true, telegram: true, discord: true)
        func delivers(_ channel: CapacityAlertChannel) -> Bool {
            CapacityAlertChannelSettings(settings: settings, telegramCredentialPresent: true, discordCredentialPresent: true)
                .isEnabled(channel, routing: routing)
        }
        XCTAssertFalse(delivers(.telegram) || delivers(.discord))
        settings.telegramAlertsEnabled = true
        settings.discordAlertsEnabled = true
        XCTAssertTrue(delivers(.telegram) && delivers(.discord))

        // Half on, from the advanced window: nothing is sent, so the switch has to say off.
        settings.telegram.isEnabled = false
        XCTAssertFalse(settings.telegramAlertsEnabled)

        let page = try block("struct LedgerAlertsPage", in: try source("Ledger/LedgerInspectorPanels.swift"))
        for half in ["telegramNotificationsEnabled", "discordNotificationsEnabled"] {
            XCTAssertFalse(page.contains(half), "\(half) alone delivers nothing")
        }
    }

    /// The History window can be filtered to one provider. Nothing in the Ledger shows that filter, so
    /// following it made the totals and the trend lines quietly wrong.
    func testTheLedgerDoesNotFollowTheHistoryWindowsFilter() throws {
        let usage = try block("struct LedgerUsagePage", in: try source("Ledger/LedgerInspector.swift"))
        XCTAssertTrue(usage.contains("model.ledgerUsage"))
        XCTAssertFalse(usage.contains("model.historyUsage"))
        let board = try source("Ledger/LedgerBoardView.swift")
        XCTAssertTrue(board.contains("model.ledgerLimitSamples"))
        XCTAssertFalse(board.contains("model.limitHistorySamples"))
        let line = try block("struct LedgerSparkline: View", in: board)
        XCTAssertTrue(line.contains("display.shown("), "the line runs the same way as the number above it")
    }

    /// Waiting once and then refreshing could land seconds after a pass that finished during the wait.
    func testAChangedSourceAsksAgainAfterEachWait() throws {
        let watcher = try block("private func armSourceFileWatcher()", in: try source("ViewModels/TokenPilotViewModel.swift"))
        XCTAssertTrue(watcher.contains("while let delay = self?.sourceChangeDelay, delay > 0"))
    }

    /// A stored interval the picker does not list leaves the control blank.
    func testBothSettingsScreensOfferTheSameRefreshIntervals() throws {
        let legacy = try source("Views/SettingsScreen.swift")
        let page = try block("struct LedgerGeneralPage", in: try source("Ledger/LedgerInspector.swift"))
        let presets = legacy.components(separatedBy: "RefreshIntervalPreset(seconds: ").dropFirst().compactMap { $0.split(separator: ",").first }
        XCTAssertFalse(presets.isEmpty)
        XCTAssertTrue(page.contains("options: [\(presets.joined(separator: ", "))]"))
    }

    func testProvidersAreOneTable() throws {
        let panels = try source("Ledger/LedgerInspectorPanels.swift")
        let page = try block("struct LedgerProvidersPage", in: panels)
        XCTAssertTrue(page.contains("Provider.allCases.filter { model.isProviderEnabled($0) }"))
        XCTAssertTrue(page.contains("Provider.allCases.filter { !model.isProviderEnabled($0) }"), "the ones that are off are still there to turn on")
        XCTAssertTrue(page.contains("model.checkAllConnections()"))

        let row = try block("private struct LedgerProviderSetupRow", in: panels)
        for action in [
            "model.setProvider(provider, isEnabled:", "model.saveAPIKey(for: provider)", "model.deleteAPIKey(for: provider)",
            "model.chooseProviderSourceFolder(provider)", "model.clearProviderSourceFolder(provider)", "model.checkConnection(provider)"
        ] {
            XCTAssertTrue(row.contains(action), action)
        }
    }

    /// Small label, giant number, bar, all in a rounded box: the card every generated dashboard opens with.
    func testTheHeroIsNotACard() throws {
        let board = try source("Ledger/LedgerBoardView.swift")
        let hero = try block("struct LedgerHero: View", in: board)
        XCTAssertFalse(hero.contains("LedgerPanel"))
        XCTAssertFalse(hero.contains("LedgerChip"))
        XCTAssertTrue(hero.contains("LedgerRuler("))
        XCTAssertTrue(hero.contains("divisions: window.rulerDivisions"))
        // Nothing sits above the number, so what makes this window the one shown has to be said beside it.
        XCTAssertTrue(hero.contains("board.constrained"))
        XCTAssertTrue(hero.contains("window.source.label(language)"), "whether the number is official stays visible")

        // The gear in the header opened what the footer already opens by name.
        let header = try block("private var header: some View", in: board)
        XCTAssertFalse(header.contains("onOpenLedgerInspector"))
        XCTAssertFalse(header.contains("appMark"))
        XCTAssertTrue(header.contains("MOCK"))
        XCTAssertTrue(try block("private var footer: some View", in: board).contains("board.settings"))
    }

    /// With enough providers today's numbers were the first thing pushed off the bottom.
    func testTodayStripSitsOutsideTheScrollView() throws {
        let root = try block("struct LedgerRootView: View", in: source("Ledger/LedgerBoardView.swift"))
        XCTAssertFalse(try block("private func boardBody(", in: root).contains("todayStrip"))
        XCTAssertFalse(try block("private var content: some View", in: root).contains("todayStrip"))
        XCTAssertTrue(try block("private var footer: some View", in: root).contains("todayStrip"))
        XCTAssertTrue(try block("var body: some View", in: root).contains("footer"))
    }

    /// Every healthy number, bar and switch was the same sky blue, so nothing on the board stood out.
    func testHealthyWindowsHaveNoColour() throws {
        let tokens = try source("Ledger/LedgerTokens.swift")
        let palette = try block("enum LedgerPalette", in: tokens)
        XCTAssertTrue(try block("static func risk(_ risk: CapacityRisk", in: palette).contains("case .informational, .normal: return text(scheme)"))
        XCTAssertTrue(try block("static func bar(_ risk: CapacityRisk", in: palette).contains("case .informational, .normal: return meter(scheme)"))
        XCTAssertFalse(palette.contains("static func accent("), "selection follows the accent colour the user chose in macOS")

        // SF Mono on every figure reads as a costume; the system face has fixed-width digits of its own.
        XCTAssertFalse(tokens.contains("design: .monospaced"))
        XCTAssertTrue(try block("static func number(", in: tokens).contains(".monospacedDigit()"))
    }

    func testPaletteIsNeutralAndReadable() throws {
        for name in ["background", "surface", "surfaceRaised", "border", "borderStrong", "text", "textMuted", "textFaint", "meter"] {
            for rgb in try colours(name) {
                XCTAssertLessThanOrEqual((rgb.max() ?? 0) - (rgb.min() ?? 0), 4, "\(name) is tinted")
            }
        }
        for ground in ["background", "surface"] {
            for name in ["text", "textMuted", "textFaint", "ok", "warning", "danger"] {
                for (ink, paper) in zip(try colours(name).prefix(2), try colours(ground)) {
                    XCTAssertGreaterThanOrEqual(contrast(ink, paper), 4.5, "\(name) on \(ground)")
                }
            }
        }
    }

    func testLedgerHonoursReduceMotionAndContrast() throws {
        for ground in ["background", "surface"] {
            for (names, minimum) in [(["text", "textMuted", "textFaint", "ok", "warning", "danger"], 7.0), (["border", "borderStrong"], 3.0)] {
                for name in names {
                    let increased = try colours(name).suffix(2)
                    XCTAssertEqual(try colours(name).count, 4, "\(name) needs its own pair for Increase Contrast")
                    for (ink, paper) in zip(increased, try colours(ground)) {
                        XCTAssertGreaterThanOrEqual(contrast(ink, paper), minimum, "\(name) on \(ground)")
                    }
                }
            }
        }

        // The debug profile and the system setting are read in one place, and every view uses it.
        let tokens = try source("Ledger/LedgerTokens.swift")
        XCTAssertTrue(tokens.contains("(tokenPilotContrastOverride ?? colorSchemeContrast) == .increased"))
        XCTAssertTrue(tokens.contains("tokenPilotReduceMotionOverride ?? accessibilityReduceMotion"))
        for path in ["LedgerTokens", "LedgerInspector", "LedgerInspectorPanels", "LedgerBoardView"] {
            XCTAssertFalse(try source("Ledger/\(path).swift").contains("@Environment(\\.colorScheme)"), "\(path) would ignore Increase Contrast")
        }

        let refresh = try block("struct LedgerIconButton", in: tokens)
        XCTAssertTrue(refresh.contains("let spins = isSpinning && !reduceMotion"))
        XCTAssertTrue(refresh.contains(".rotationEffect(.degrees(spins ? 360 : 0))"))
        XCTAssertTrue(refresh.contains(".opacity(isSpinning && reduceMotion ? 0.4 : 1)"), "a refresh still has to show without the spin")
        let hero = try block("struct LedgerHero", in: try source("Ledger/LedgerBoardView.swift"))
        XCTAssertTrue(hero.contains(".contentTransition(reduceMotion ? .identity : .numericText())"))
    }

    /// Dark and light, then the same two for Increase Contrast where the colour has them.
    private func colours(_ name: String) throws -> [[Double]] {
        let palette = try block("enum LedgerPalette", in: source("Ledger/LedgerTokens.swift"))
        let body = try block("static func \(name)(_ scheme: LedgerScheme)", in: palette)
        let values = body.components(separatedBy: ": 0x").dropFirst().compactMap { UInt32($0.prefix(6), radix: 16) }
        XCTAssertTrue([2, 4].contains(values.count), "\(name): one dark and one light value")
        return values.map { hex in [16, 8, 0].map { Double((hex >> $0) & 0xFF) } }
    }

    private func contrast(_ a: [Double], _ b: [Double]) -> Double {
        func luminance(_ rgb: [Double]) -> Double {
            zip(rgb, [0.2126, 0.7152, 0.0722]).reduce(0) { sum, part in
                let channel = part.0 / 255
                return sum + part.1 * (channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4))
            }
        }
        let (light, dark) = (max(luminance(a), luminance(b)), min(luminance(a), luminance(b)))
        return (light + 0.05) / (dark + 0.05)
    }
}
