#if DEBUG
import SwiftUI
import AppKit
import TokenCore

/// Headless PNG rendering for the Ledger shell, used by design review without screen recording
/// permissions. Uses SwiftUI's ImageRenderer (CoreGraphics) rather than an off-screen NSWindow,
/// so it also works when the process has no window-server connection (CI, ssh, sandboxed shell).
@MainActor
enum LedgerDebugRenderer {
    static func renderAll(to directory: URL, appearance: String = "dark", scenario: String = "claudeOfficialFresh") -> [String] {
        let environment: [String: String] = [
            "TOKENPILOT_UI_TESTING": "1",
            "TOKENPILOT_DEBUG_SCENARIO": scenario,
            "TOKENPILOT_DEBUG_SCREEN": "overview",
            "TOKENPILOT_DEBUG_LANGUAGE": "ko",
            "TOKENPILOT_DEBUG_APPEARANCE": appearance
        ]
        guard let fixture = TokenPilotDebugFixture.resolve(environment: environment) else { return [] }
        let model = TokenPilotViewModel(debugFixture: fixture)
        let scheme: ColorScheme = appearance == "light" ? .light : .dark

        var written: [String] = []
        // A multi-provider showcase only for the design preview (never reaches the app).
        let showcase = showcaseModel(from: fixture)
        let showcaseBoard = LedgerRootView(model: showcase)
            .environment(\.colorScheme, scheme)
            .environment(\.ledgerHeadless, true)
        if write(showcaseBoard, name: "ledger-board-showcase-\(appearance).png", directory: directory) {
            written.append("ledger-board-showcase-\(appearance).png")
        }
        let board = LedgerRootView(model: model)
            .environment(\.colorScheme, scheme)
            .environment(\.ledgerHeadless, true)
        if write(board, name: "ledger-board-\(appearance).png", directory: directory) {
            written.append("ledger-board-\(appearance).png")
        }
        for tab in LedgerInspectorTab.allCases {
            let view = LedgerInspectorView(model: model, selection: LedgerInspectorSelection(tab))
                .environment(\.colorScheme, scheme)
                .environment(\.ledgerHeadless, true)
            if write(view, name: "ledger-\(tab.rawValue)-\(appearance).png", directory: directory) {
                written.append("ledger-\(tab.rawValue)-\(appearance).png")
            }
        }
        return written
    }

    private static func showcaseModel(from base: TokenPilotDebugFixture) -> TokenPilotViewModel {
        let model = TokenPilotViewModel(debugFixture: base)
        let scenarios = ["codexConnectorExperimental", "antigravityBridge", "deepseekOfficialBalance", "opencodeLocalSessions", "kiroCreditMetered"]
        for scenario in scenarios {
            let environment: [String: String] = [
                "TOKENPILOT_UI_TESTING": "1",
                "TOKENPILOT_DEBUG_SCENARIO": scenario,
                "TOKENPILOT_DEBUG_SCREEN": "overview",
                "TOKENPILOT_DEBUG_LANGUAGE": "ko"
            ]
            guard let fixture = TokenPilotDebugFixture.resolve(environment: environment) else { continue }
            let existing = Set(model.snapshots.map(\.provider))
            model.snapshots.append(contentsOf: fixture.snapshots.filter { !existing.contains($0.provider) })
            model.capacityAssessments.append(contentsOf: fixture.capacityAssessments)
            model.capacityPresentations.append(contentsOf: fixture.capacityAssessments.map { CapacityPresentationMapper().map($0) })
        }
        return model
    }

    private static func write<Content: View>(_ content: Content, name: String, directory: URL) -> Bool {
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return false }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try png.write(to: directory.appendingPathComponent(name))
            return true
        } catch {
            return false
        }
    }
}
#endif
