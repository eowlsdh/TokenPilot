# TokenApp Knowledge

## OVERVIEW

`TokenApp`는 macOS 메뉴바 앱의 SwiftUI 레이어입니다. App lifecycle, popover 화면, ViewModel orchestration, 디자인 시스템, localization catalog를 소유하고 `TokenCore`를 조립합니다.

## STRUCTURE

```text
TokenApp/
├── TokenMonitorApp.swift         # @main, accessory app, status item, popover and windows
├── Ledger/                       # popover board, Inspector, tokens, debug render
├── ViewModels/                   # TokenPilotViewModel
├── Views/                        # advanced history/settings windows, components
├── DesignSystem/                 # app-local visual tokens and glass components
└── Resources/                    # Localizable.xcstrings
```

## WHERE TO LOOK

| Task | Location | Notes |
|------|----------|-------|
| app startup | `TokenMonitorApp.swift` | `NSApplication` accessory mode and menu-bar label |
| state/orchestration | `ViewModels/TokenPilotViewModel.swift` | refresh, settings, alerts, keychain commands |
| popover board | `Ledger/LedgerBoardView.swift` | hero, provider rows, today strip, first-run setup |
| Inspector | `Ledger/LedgerInspector.swift`, `Ledger/LedgerInspectorPanels.swift` | usage, providers, alerts, menu bar, general, privacy |
| Ledger colours and controls | `Ledger/LedgerTokens.swift` | `LedgerPalette`, `LedgerScheme`, system control wrappers |
| advanced history | `Views/HistoryScreen.swift` | charts, export copy, empty states |
| advanced settings | `Views/SettingsScreen.swift` | setup guide, diagnostics, budget, experimental options |
| old overview | `Views/OverviewScreen.swift` | not reachable from the Ledger shell |
| reusable UI | `Views/Components.swift` | cards, status badges, charts, provider marks |
| advanced window styling | `DesignSystem/TokenPilotDesign.swift` | color, spacing, material, localization helper |
| strings | `Resources/Localizable.xcstrings` | catalog for the advanced windows; Ledger copy is in `TokenCore/Ledger/LedgerText.swift` |

## CONVENTIONS

- Keep `TokenMonitorApp.swift` thin; app behavior belongs in `TokenPilotViewModel` or `TokenCore`.
- `LedgerRootView` is the popover. The Inspector and the advanced windows are separate `NSWindow`s; there is no route/router layer.
- Ledger views use `LedgerPalette`, `LedgerType` and `LedgerMetrics`, read `\.ledgerScheme` rather than `\.colorScheme`, and never import the card or glass styles. The advanced windows use `TokenPilotDesign`.
- Views under `Ledger/` must also draw with `\.ledgerHeadless`, which is what the debug render uses.
- Numeric/menu-bar status text should stay compact and monospaced where already designed.
- `TokenPilotViewModel` can coordinate services, but pure parsing, persistence, and formatting logic should move to `TokenCore`.
- File-picker and source-selection flows must preserve bookmark handling through `TokenCore`.
- For visible text in the advanced windows, update both `.xcstrings` and core fallback localization when applicable. Ledger text goes in all five tables of `LedgerText.swift`.

## ANTI-PATTERNS

- Do not expose saved Telegram/Discord secrets; SecureField placeholders and status labels should reveal presence only.
- Do not trigger provider refresh loops for settings changes unrelated to usage data.
- Do not show sample/mock usage as connected data.
- Do not turn menu-bar UI into a full dashboard surface; keep the popover compact and scan-friendly.
- Do not duplicate provider parsing or quota math in views.

## TEST EXPECTATIONS

- Add `Tests/TokenMonitorTests.swift` coverage for menu-bar title, localized copy, risk labels, UI-facing formatter behavior, and app-level regressions.
- For behavior rooted in `TokenPilotViewModel` but expressible as pure logic, prefer testing the `TokenCore` service extracted for it.
