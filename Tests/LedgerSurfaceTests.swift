import XCTest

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

        let history = try block("private func openLegacyHistoryWindow()", in: source("TokenMonitorApp.swift"))
        XCTAssertTrue(history.contains("LedgerBanner(model: model)"))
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
}
