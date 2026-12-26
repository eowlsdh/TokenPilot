import AppKit
import StoreKit
import TokenCore
// Xcode 27 or later: the calls below need SDK symbols that older toolchains, such as a CI runner's,
// may not have. A build made with one of those never asks, so ship the App Store build from 27.
#if canImport(DeclaredAgeRange) && compiler(>=6.4)
import DeclaredAgeRange
#endif

/// Apple's Declared Age Range API, for California's AB 1043.
///
/// Only the App Store build asks: the law covers apps from a covered app store, and only that
/// build is signed with the entitlement. It runs sandboxed and the other builds do not.
/// California's signal starts with macOS 27.3; earlier systems are not asked.
@MainActor
struct SystemAgeSignalSource: AgeSignalSource {
    /// Why the window is there, in the person's language.
    let explanation: String

    func requirement() async -> AgeSignalRequirement {
#if canImport(DeclaredAgeRange) && compiler(>=6.4)
        guard ProviderSourceAccess.isSandboxed else { return .unknown }
        if #available(macOS 27.3, *) {
            // Read for this decision only. Apple asks that it not be stored with customer data.
            return .resolve(storefrontCountry: await Storefront.current?.countryCode)
        }
#endif
        return .unknown
    }

    func requestSignal() async -> AgeSignal? {
#if canImport(DeclaredAgeRange) && compiler(>=6.4)
        if #available(macOS 27.3, *) {
            let window = makeWindow()
            let sheetObserver = allowQuitting(whileSheetIsOn: window)
            window.center()
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            defer {
                NotificationCenter.default.removeObserver(sheetObserver)
                window.close()
            }

            let gates = AgeSignal.gates
            do {
                switch try await AgeRangeService.shared.requestAgeRange(ageGates: gates.0, gates.1, gates.2, in: window) {
                case .declinedSharing:
                    return .declined
                case .sharing(let range):
                    return .shared(lowerBound: range.lowerBound, upperBound: range.upperBound)
                // A response this build cannot read is not an answer, so it is asked again.
                @unknown default:
                    return nil
                }
            } catch {
                // The person closed or refused the system's age range setup.
                if case AgeRangeService.Error.declinedOnboarding = error { return .declined }
                return nil
            }
        }
#endif
        return nil
    }

    /// The system hangs its sheet on a window, and a menu bar app has none at launch. The popover
    /// will not do: it closes as soon as something else takes the click.
    ///
    /// On macOS 27.3 the sheet was 241 points tall and covered the top of the window, so the reason
    /// goes below that. The first request took over seven seconds to show the sheet; until then the
    /// space it will cover shows progress.
    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 360),
            styleMask: [.titled],
            backing: .buffered,
            defer: false
        )
        window.title = "TokenPilot"
        window.isReleasedWhenClosed = false

        let progress = NSProgressIndicator()
        progress.style = .spinning
        progress.translatesAutoresizingMaskIntoConstraints = false
        progress.startAnimation(nil)
        let label = NSTextField(wrappingLabelWithString: explanation)
        label.alignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        if let content = window.contentView {
            content.addSubview(progress)
            content.addSubview(label)
            NSLayoutConstraint.activate([
                progress.centerXAnchor.constraint(equalTo: content.centerXAnchor),
                progress.centerYAnchor.constraint(equalTo: content.topAnchor, constant: 124),
                label.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
                label.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
                label.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -24)
            ])
        }
        return window
    }

    /// AppKit refuses to quit while a sheet is up, and nothing else on this window closes it.
    /// The system makes the sheet, so it can only be changed once it is attached.
    private func allowQuitting(whileSheetIsOn window: NSWindow) -> any NSObjectProtocol {
        NotificationCenter.default.addObserver(
            forName: NSWindow.willBeginSheetNotification, object: window, queue: .main
        ) { _ in
            Task { @MainActor in window.attachedSheet?.preventsApplicationTerminationWhenModal = false }
        }
    }
}
