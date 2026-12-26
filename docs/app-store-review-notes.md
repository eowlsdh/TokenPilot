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

**Age range request (California AB 1043).** On macOS 27.3 or later, at launch, the app may open a small
window saying why, and ask for the age range with Apple's Declared Age Range API. It does so only when
the App Store account is in the United States, and not again once it has had an answer. Apple's sheet can
take several seconds to appear; the window shows progress until then. If the request fails, it is made
again at a later launch, at most once a day. The window closes by itself. The range stays in memory and is
not saved or sent; the app saves only that the request was answered, or until then the time of the last
attempt. No feature changes with the answer, and declining changes nothing.

**To see the app do something without installing an assistant:** click the menu bar item, then
**Settings** at the bottom right of the popover → **Privacy** → turn on "Preview sample data when no
source is connected". The popover fills with example values and shows a MOCK label.

**What is read:** token counts, request counts, timestamps, model names, message IDs, and the quota
percentages the assistants publish; for opencode and Command Code, also the project folder name. Prompts and responses are never extracted, stored, or sent. This build never reads
browser cookies, other apps' Keychain items, or the sign-in tokens and credential files of other tools.
(The version we distribute outside the App Store has opt-in lookups that use an assistant's own sign-in. Our
privacy policy lists them and says they are not in this build.)

**Other companies' names:** the names of the tools appear only as text, to say which tool a number belongs
to. This build contains none of their logos, and the app is not affiliated with them.

**Network use.** By default the app itself sends nothing. It makes a request only for: balance and
usage at providers whose API key the user saved (DeepSeek, MiniMax, Z.ai, OpenRouter); provider status
pages when the user checks all connections; and Telegram or Discord alerts the user configures. The age
range and account country checks above are handled by macOS, which may contact Apple. The app has no
account, no analytics, and no telemetry.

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

- [x] Sandbox configuration builds at the current floor (checked 2026-12-25):
      `TOKENPILOT_ENTITLEMENTS="$PWD/Resources/TokenPilot-AppStore.entitlements" ./build.sh`
      — app-sandbox, user-selected read-only, and network client all present in the signed bundle.
- [x] `make build-strict` and `make test` exit 0; `gitleaks` clean on history, worktree, and staged
      diff.
- [x] Bundle metadata: version 1.2.2 (7), `LSMinimumSystemVersion` 15.0, `LSUIElement`,
      `com.tokenpilot.macos`, privacy manifest, icon, and string catalog all present.
- [x] The build is signed for distribution: `xcodebuild archive` with the `TokenPilot-AppStore` scheme, then
      `-exportArchive` with method `app-store-connect` and automatic signing (checked 2026-12-26 on 1.2.2 (7), which contains no `ProviderMark-*` file).
- [x] Version and OS floor each have exactly one source (`project.yml`); tests pin that `build.sh`
      reads rather than restates them, and that SwiftPM and Xcode agree.
- [x] Listing copy drafted in `docs/app-store-listing.md`; the privacy, network and screen claims were
      checked against the code (twelve providers, five languages).
- [x] All four READMEs state the macOS 15 requirement.

**Needs a person — cannot be done headlessly:**

- [x] **Screenshots.** Four in English and four in Korean, composed from made-up data by
      `Scripts/generate-app-store-screenshots.py`. The other languages use the English ones.
- [x] **Grant one folder in the sandboxed build** (Inspector → Providers → "Choose folder…") and confirm
      the provider's values appear. Confirmed on 2026-12-24 with made-up data on the Mac used for
      development; not on macOS 15, and not with a real account.
- [x] **The Claude connect command ships in the submitted build.** The path was run end to end
      in a sandboxed build on 2026-12-24 with made-up values. Whether review accepts a command that the user
      pastes into Terminal (guidelines 2.4.5 and 2.5.2) is Apple's call.
- [x] **The optional usage lookups do not ship in the App Store build** (2026-12-25). A sandboxed build hides
      them and Codex limit hints, and ignores consent that is already in the settings; tests cover both paths
      that read a provider.
- [ ] **Have a native speaker read the Japanese and Chinese copy**, in the app and in the listing. An AI
      review on 2026-12-25 fixed mistranslations and missing sentences; no native speaker has read it.
- [ ] **Icon Composer.** The icon is still a legacy `.appiconset` / `.icns`. It renders correctly on
      macOS 26 but does not get the layered treatment, and producing a `.icon` needs the GUI tool.
      Cosmetic, not blocking.
- [x] **Privacy policy URL:** https://github.com/eowlsdh/TokenPilot/blob/main/docs/PRIVACY.md. It is public, and
      the app opens it from Inspector → Privacy. Merge this branch first, so the page matches the build.
- [x] **Support URL:** https://daejinlab.com/contact/, saved for English on 2026-12-25. The page is in Korean and
      gives a contact email.
- [x] App Store Connect record created on 2026-12-25 (macOS, primary language English, `com.tokenpilot.macos`).
      Set its version to the one you upload; it starts as 1.0.
- [x] Build 1.2.1 (6), without third-party logos, attached in place of (5); listing entered in five languages,
      screenshots replaced, App Privacy published as "Data Not Collected" (2026-12-25).
- [x] Review contact, age rating (4+), content rights (no third-party content), price (free), and countries
      (174, without mainland China, which asks for extra filings).
- [x] 1.2.1 (6) was submitted on 2026-12-25 and withdrawn on 2026-12-26 before review started, because it
      does not ask for the age range.
- [x] **1.2.2 (7) submitted for review on 2026-12-26 at 09:52 KST**, with the listing in five languages and the
      notes above updated. Release after approval is manual.
- [x] Age rating questionnaire: "Age Assurance" stays "No" (checked 2026-12-26). The form asks for controls that
      restrict content or features, and nothing in the app depends on age. Apple's definition names the
      Declared Age Range API as an example, so review may ask; the notes above explain the request.

**Before submitting a version that asks for the age range** (run both on the exported app; checked 2026-12-26
on 1.2.2 (7), exported on this Mac from the same archive that was uploaded):

- [x] `otool -L TokenPilot.app/Contents/MacOS/TokenPilot` lists `DeclaredAgeRange`. **If it does not,
      the build was made with a toolchain older than Xcode 27, which leaves the age request out without
      any error.**
- [x] `codesign -d --entitlements - TokenPilot.app` shows `com.apple.developer.declared-age-range`.
