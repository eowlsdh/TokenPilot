# App Store review notes

Draft text for App Store Connect. Update the version line before each submission.

## Review notes (paste into "Notes" for the reviewer)

TokenPilot is a menu bar utility that shows how much of your AI coding assistant quota is left. It
reads usage metadata that those tools already write on this Mac.

**Why the app asks you to choose folders.** The app is sandboxed, so it can only read folders you
select. On first run the popover says "No providers connected yet", and its "Open provider settings"
button opens **Inspector → Providers**. Each assistant that is switched on there has a "Choose folder…"
link; the four that use an API key (DeepSeek, MiniMax, Z.ai, OpenRouter) have a key field instead.
Selecting a folder grants read-only access to it, and the app reads no other folder of yours. It works
with zero, one, or several folders granted — each assistant is optional.

**Typical folders a tester would grant** (all created by the assistants themselves, not by us):

| Assistant | Folder |
|---|---|
| Claude Code | `~/.claude/projects` |
| Codex | `~/.codex` |
| opencode | `~/.local/share/opencode` |
| Kiro | `~/.kiro` |
| Command Code | `~/.commandcode/projects` |
| Grok | `~/.grok/sessions` |
| JetBrains AI Assistant | `~/Library/Application Support/JetBrains` |

**Claude Code limits (optional).** Claude Code reports its 5-hour and weekly limits only to its status
line command. Inspector → Providers → Claude Code has a "Copy connect command" button: the user pastes the
command into Terminal, and their own shell backs up Claude Code's settings and adds this app's executable
to the status line. The app never opens or changes those settings itself, installs no script, and downloads
nothing. Claude Code then runs our executable with the `capture` argument; it reads the JSON on stdin and
saves the limits, token counts, model name, and cost inside the app's container. "Copy disconnect command"
undoes it.

**To see the app do something without installing an assistant:** click the menu bar item, then
**Settings** at the bottom right of the popover → **Privacy** → turn on "Preview sample data when no
source is connected". The popover fills with example values and shows a MOCK label.

**What is read:** token counts, request counts, timestamps, model names, and the quota percentages
the assistants publish. Prompts and responses are never extracted, stored, or sent. Browser cookies
and other apps' Keychain items are never read. OAuth tokens and credential files are not read by
default.

**Optional usage lookups.** For Claude, Codex, Grok, OpenCode Go, and Kiro the user can turn on a
usage lookup in Inspector → General → "Open advanced settings". Each is off until the user gives
explicit consent. While it is on, the app reads the
sign-in token or key that the assistant's own tool saved on this Mac, sends it only to that
provider to ask for usage or the plan, and keeps it in memory; it is never stored, logged, or
exported. The Grok weekly lookup does not run in a sandboxed build. The full list of what each lookup
reads is in our privacy policy under "Opt-in usage lookups".

**Network use.** Nothing is sent anywhere by default. The app makes a request only for: balance and
usage at providers whose API key the user saved (DeepSeek, MiniMax, Z.ai, OpenRouter); provider status
pages when the user checks all connections; the optional usage lookups above; Codex limit hints, if
turned on; and Telegram or Discord alerts the user configures. The app has no account, no analytics,
and no telemetry.

## App Privacy answers

- **Data collection:** None. `PrivacyInfo.xcprivacy` declares no collected data types and no
  tracking; the required-reason API declarations are UserDefaults (CA92.1) and file timestamp
  (C617.1).
- **Third-party analytics/SDKs:** None. The app has no third-party dependencies.

## Description points worth keeping accurate

- Say "usage and limit hints," not "official quota," for providers where TokenPilot infers from local
  activity — the app itself labels those as local activity, and the store text should match.
- The Grok local reading is remaining **context window**, not subscription quota.
- Do not imply affiliation with Anthropic, OpenAI, Google, xAI, DeepSeek, AWS, or JetBrains; the
  README's non-affiliation line should also appear in the store description.

## Pre-submission checklist

Split by what a machine can settle and what needs a person in front of the screen. A tick means it
was checked on 2026-12-22 on the `redesign/ledger-v2` branch; run everything again for the build you
submit.

**Settled and re-checkable by running the commands:**

- [ ] Sandbox configuration builds at the current floor (last checked 2026-08-21, before the new
      popover and Inspector):
      `TOKENPILOT_ENTITLEMENTS="$PWD/Resources/TokenPilot-AppStore.entitlements" ./build.sh`
      — app-sandbox, user-selected read-only, and network client all present in the signed bundle.
- [x] `make build-strict` and `make test` exit 0; `gitleaks` clean on history, worktree, and staged
      diff.
- [x] Bundle metadata: version 1.1.1 (3), `LSMinimumSystemVersion` 15.0, `LSUIElement`,
      `com.tokenpilot.macos`, privacy manifest, icon, and string catalog all present.
- [ ] The build you submit is signed with the real Team ID.
- [x] Version and OS floor each have exactly one source (`project.yml`); tests pin that `build.sh`
      reads rather than restates them, and that SwiftPM and Xcode agree.
- [x] Listing copy drafted in `docs/app-store-listing.md`; the privacy, network and screen claims were
      checked against the code (twelve providers, five languages).
- [x] All four READMEs state the macOS 15 requirement.

**Needs a person — cannot be done headlessly:**

- [ ] **Screenshots.** Five shots specified in `docs/app-store-listing.md`. The popover has to be
      opened by hand and screen capture needs permission this environment does not have.
- [x] **Grant one folder in the sandboxed build** (Inspector → Providers → "Choose folder…") and confirm
      the provider's values appear. Confirmed on 2026-12-24 with made-up data on the Mac used for
      development; not on macOS 15, and not with a real account.
- [ ] **Decide whether the Claude connect command ships in the App Store build.** The path was run end to end
      in a sandboxed build on 2026-12-24 with made-up values. Whether review accepts a command that the user
      pastes into Terminal (guidelines 2.4.5 and 2.5.2) is Apple's call.
- [ ] **Decide whether the optional usage lookups ship in the App Store build.** They use another
      tool's saved sign-in token, which a reviewer may question. Apart from Grok weekly, how they
      behave in the sandbox has not been checked. If they are removed, delete their paragraph above
      and the matching sentences in the listing.
- [ ] **Have a native speaker read the Japanese and Chinese copy**, in the app and in the listing. It
      is machine-translated.
- [ ] **Icon Composer.** The icon is still a legacy `.appiconset` / `.icns`. It renders correctly on
      macOS 26 but does not get the layered treatment, and producing a `.icon` needs the GUI tool.
      Cosmetic, not blocking.
- [ ] **Publish the privacy policy.** App Store Connect asks for its URL, and the notes above refer to
      it. The text is `docs/PRIVACY.md`; no published page is recorded in this repository.
- [ ] App Store Connect: create the record, upload the build, answer App Privacy from the section
      above.
