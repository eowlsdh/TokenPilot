#if DEBUG
import SwiftUI
import AppKit
import TokenCore

/// Headless PNG rendering for the Ledger shell, used by design review without screen recording
/// permissions. Uses SwiftUI's ImageRenderer (CoreGraphics) rather than an off-screen NSWindow,
/// so it also works when the process has no window-server connection (CI, ssh, sandboxed shell).
@MainActor
enum LedgerDebugRenderer {
    private struct UsageError: Error {
        let message: String
    }

    private struct Options {
        let directory: URL
        let appearance: String
        let scenario: TokenPilotDebugScenario
        let language: TokenPilotLanguage
        let expanded: Bool

        /// A misspelt scenario used to render the empty one, which looks like a finding.
        init(_ arguments: [String]) throws {
            func value(_ flag: String) throws -> String? {
                guard let index = arguments.firstIndex(of: flag) else { return nil }
                guard index + 1 < arguments.count, !arguments[index + 1].hasPrefix("--") else {
                    throw UsageError(message: "\(flag) needs a value")
                }
                return arguments[index + 1]
            }
            guard let path = try value("--render-ledger") else { throw UsageError(message: "--render-ledger needs a value") }
            let scenarioName = try value("--scenario") ?? TokenPilotDebugScenario.claudeOfficialFresh.rawValue
            guard let scenario = TokenPilotDebugScenario(rawValue: scenarioName) else {
                throw UsageError(message: "unknown scenario \(scenarioName); one of: \(TokenPilotDebugScenario.allCases.map(\.rawValue).joined(separator: ", "))")
            }
            let languageName = try value("--language") ?? TokenPilotLanguage.ko.rawValue
            guard let language = TokenPilotLanguage(rawValue: languageName), language != .system else {
                throw UsageError(message: "unknown language \(languageName); one of: \(TokenPilotLanguage.allCases.filter { $0 != .system }.map(\.rawValue).joined(separator: ", "))")
            }
            directory = URL(fileURLWithPath: path)
            appearance = arguments.contains("--light") ? "light" : "dark"
            self.scenario = scenario
            self.language = language
            expanded = arguments.contains("--expanded")
        }
    }

    /// `--render-ledger <dir> [--light] [--scenario <name>] [--language <code>] [--expanded]`
    static func run(arguments: [String]) -> Int32 {
        do {
            let names = renderAll(try Options(arguments))
            print(names.joined(separator: "\n"))
            return names.isEmpty ? 1 : 0
        } catch let error as UsageError {
            FileHandle.standardError.write(Data("TokenPilot: \(error.message)\n".utf8))
            return 2
        } catch {
            return 2
        }
    }

    private static func fixture(_ scenario: TokenPilotDebugScenario, _ language: TokenPilotLanguage) -> TokenPilotDebugFixture? {
        TokenPilotDebugFixture.resolve(environment: [
            "TOKENPILOT_UI_TESTING": "1",
            "TOKENPILOT_DEBUG_SCENARIO": scenario.rawValue,
            "TOKENPILOT_DEBUG_SCREEN": "overview",
            "TOKENPILOT_DEBUG_LANGUAGE": language.rawValue
        ])
    }

    private static func renderAll(_ options: Options) -> [String] {
        let directory = options.directory
        let appearance = options.appearance
        guard let fixture = fixture(options.scenario, options.language) else { return [] }
        let model = TokenPilotViewModel(debugFixture: fixture)
        let scheme: ColorScheme = appearance == "light" ? .light : .dark
        let expanded: Set<Provider> = options.expanded ? Set(Provider.allCases) : []

        var written: [String] = []
        // A multi-provider showcase only for the design preview (never reaches the app).
        let showcase = showcaseModel(from: fixture, language: options.language)
        let showcaseBoard = LedgerRootView(model: showcase, expanded: expanded)
            .environment(\.colorScheme, scheme)
            .environment(\.ledgerHeadless, true)
        if write(showcaseBoard, name: "ledger-board-showcase-\(appearance).png", directory: directory) {
            written.append("ledger-board-showcase-\(appearance).png")
        }
        let board = LedgerRootView(model: model, expanded: expanded)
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

    private static func showcaseModel(from base: TokenPilotDebugFixture, language: TokenPilotLanguage) -> TokenPilotViewModel {
        let model = TokenPilotViewModel(debugFixture: base)
        let scenarios: [TokenPilotDebugScenario] = [.codexConnectorExperimental, .antigravityBridge, .deepseekOfficialBalance, .opencodeLocalSessions, .kiroCreditMetered]
        for scenario in scenarios {
            guard let fixture = fixture(scenario, language) else { continue }
            let existing = Set(model.snapshots.map(\.provider))
            model.snapshots.append(contentsOf: fixture.snapshots.filter { !existing.contains($0.provider) })
            let added = fixture.capacityAssessments.filter { !existing.contains($0.observation.seriesID.provider) }
            model.capacityAssessments.append(contentsOf: added)
            model.capacityPresentations.append(contentsOf: added.map { CapacityPresentationMapper().map($0) })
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
