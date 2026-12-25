# TokenPilot Privacy

TokenPilot is designed as a local-first macOS utility. It reads supported usage metadata from local files or values you enter manually. It does not read browser cookies or arbitrary Keychain items, and it never extracts or stores prompts or responses. Provider authentication files are not read by default. The exceptions are the usage lookups listed under "Opt-in usage lookups" below: each is off until you give explicit consent.

External notifications are optional and off by default.

## Data TokenPilot May Process Locally

- AI tool usage metadata such as token counts, request counts, limit window percentages, reset hints, timestamps, and model labels.
- The message or request ID a tool gave each record, so that the same one is not counted twice. For opencode and Command Code, also the name of the project folder (the last part of its path, not the full path). Both are saved with the usage records on your Mac. If you work directly in your home folder, that name is your macOS account name.
- After you run the connect command for Claude Code: the 5-hour and weekly limits, token counts, model name, and session cost from the status line JSON Claude Code passes to TokenPilot. Working folders, transcript paths, session IDs, and every other field in that JSON are dropped before anything is saved.
- User-selected local file or folder paths for supported metadata sources.
- Security-scoped bookmark data for user-selected Claude, Antigravity, or exact Gemini metadata files, so the app can attempt to read those sources again after relaunch.
- App preferences such as enabled providers, language, alert thresholds, and display settings.
- Optional manually entered Codex limit hints.
- Grok Build local context metadata from files named `signals.json` below `~/.grok/sessions/`. Only numeric context fields are parsed.
- Optional, default-off EXPERIMENTAL/UNOFFICIAL Grok OAuth weekly usage: after explicit consent only, the selected access token and expiry from fixed `~/.grok/auth.json` for one fixed weekly billing request (memory-only; never logged, stored, diagnosed, or exported).

## Age Range

California law asks an app from an app store to request the user's age range. The App Store version does this through Apple's Declared Age Range API, on macOS 27.3 or later, only when your App Store account is in the United States. Version 1.2.1 and earlier do not ask. The system decides whether to ask you before sharing.

To decide, TokenPilot reads the country of your App Store account from Apple's StoreKit, at launch, until the request has been answered. It does not save, log, export, or send that country.

TokenPilot receives an age range, never a birth date. It keeps the range on your Mac, in memory only: it is not saved, logged, exported, or sent by TokenPilot anywhere. To avoid asking again at every launch, TokenPilot saves a yes-or-no setting saying that the request was answered. While it has not been, TokenPilot saves the time of the last attempt, so that a failed request is made again at most once a day; that time is removed once there is an answer. Versions distributed outside the App Store do not request an age range.

These two checks are carried out by macOS and Apple's services, which may contact Apple to do so.

## Opt-in usage lookups

The App Store version does not have these lookups or the Codex limit hints: it never uses another tool's sign-in. The rest of this section is about the version distributed outside the App Store.

These are off by default. Each needs its own explicit consent in Settings and can be turned off there. While one is on, TokenPilot reads the items listed here, which the provider's own tool saved on this Mac, sends them only to that provider for the purpose listed, and keeps them in memory. Tokens and keys are never logged, stored, diagnosed, or exported, and refresh tokens are not used.

| Provider | What is read | What it is used for |
|---|---|---|
| Claude (EXPERIMENTAL/UNOFFICIAL) | Access token saved by Claude Code | Five-hour and weekly usage |
| Codex (EXPERIMENTAL/UNOFFICIAL) | Access token saved by the Codex CLI | Usage limits |
| Grok (EXPERIMENTAL/UNOFFICIAL) | Access token saved by Grok, and its expiry for weekly usage | Plan label and weekly usage, with separate consent for each |
| OpenCode Go | Up to five plan API keys (Go or Zen) saved by opencode, or the older account access token and its expiry | Plan usage; saved keys are tried in turn until one works |
| Kiro | Bearer token, its expiry, and the profile ARN (an account identifier) saved by the Kiro CLI | Usage limits; the token and the profile ARN are sent with the request |

## Data TokenPilot Should Not Collect

- Provider account passwords.
- Browser cookies or browser sessions.
- Raw prompts or raw model responses.
- Arbitrary Keychain items.
- Telegram bot tokens or Discord webhook URLs in exported usage files.
- Chat IDs, webhook URLs, or local file paths in exported usage files. Project folder names are left out too, unless you run the `export` command with `--instances`, which groups by project.
- Chosen folders, chat or team IDs, plan and balance details you typed or pasted, alert channels, or lookup consent in an exported settings file.
- Provider credentials, browser cookies, authentication databases, prompts, responses, or other session content in exported usage files, logs, or user-facing errors.
- Persisted Grok OAuth tokens or other Grok credential material. The experimental OAuth weekly path may hold a selected access token in memory only after explicit consent and must never display, log, store, diagnose, or export it.

## External Notifications

TokenPilot can optionally send alert messages to Telegram or Discord only after you configure and enable them.

External alert messages should contain usage-alert context only. They should not include credentials, provider auth material, prompts, responses, local file paths, or webhook URLs.

Telegram's Bot API places the bot token in the request URL path. TokenPilot treats those URLs as secret-bearing data: they should never be logged, exported, proxied for debugging, or shown in user-facing errors.

## Storage

TokenPilot stores app preferences locally on the Mac. Secrets you enter yourself (provider API keys, a Telegram bot token, a Discord webhook URL) are stored in TokenPilot's own Keychain items and hidden after saving. Credentials saved by other tools are not stored by TokenPilot. Grok local context never reads credential files; the opt-in usage lookups keep any consented token or key memory-only and do not persist it.

## Retention and Deletion

- Usage events, limit history, and capacity readings are kept on your Mac for 45 days. Older ones are dropped the next time TokenPilot saves that kind of record, so they can stay longer while the app or a provider is off. The Claude Code limits file and the status line snapshot hold only the latest reading. One exception: a day's usage file that TokenPilot cannot read is set aside in the `UsageHistory` folder with `corrupt` in its name, and stays until you delete it.
- To withdraw consent for an alert channel or an opt-in lookup, turn it off. The App Store version has no lookups and ignores consent that another version saved.
- To remove everything, do this in order:
  1. Delete each saved API key, Telegram token, and Discord webhook with its delete button in Settings. They are Keychain items, and deleting files does not remove them.
  2. If you connected Claude Code, run the command from Inspector → Providers → "Copy disconnect command". Then delete the backups that connecting made: the files named `settings.json.tokenpilot-backup-` and a date, next to Claude Code's `settings.json`. They are copies of your settings.
  3. If you installed the status line bridge from Settings, or ran a setup script copied from there (the App Store version offers only the one for Antigravity), put `statusLine` back in that tool's `settings.json`. The file as it was before the first install is next to it, named `settings.json.tokenpilot-backup`; delete that copy when you are done. Scripts copied from version 1.2.0 or earlier made no backup. The bridge runs from `~/Library/Application Support/TokenPilot`. For the App Store version that is not the app data folder, so delete it yourself.
  4. Use Inspector → Privacy → "Open app data folder", quit TokenPilot, and delete that folder. It holds the usage and limit records.
  5. Delete the preferences: run `defaults delete com.tokenpilot.macos` in Terminal. For the App Store version, delete `~/Library/Containers/com.tokenpilot.macos` instead; it holds both the records and the preferences.
- TokenPilot has no server and no account, so the developer holds no data to delete. A provider, Telegram, or Discord handles the requests you turned on under its own policy.

## Network Use

The default product promise is local-first. Network use is limited to features that the user explicitly enables or runs: balance and usage lookups for providers whose API key you saved, provider status pages when you check all connections, optional external notifications, an opt-in local connector, and the opt-in usage lookups listed above. Any external submission, account login, or credential-based provider access must be clearly labeled. One exception is not switched on by the user: the App Store version's age range and account country checks described under "Age Range", which macOS handles.

Grok Build local-context ingestion is local-only: TokenPilot considers only files named `signals.json` beneath `~/.grok/sessions/`, rejects symlinks, reads at most 120 files per scan, and rejects files larger than 256 KiB. It parses only numeric context fields. These values describe local context remaining and are not subscription quota, provider quota, or API billing; they must not be compared with or represented as any of those measures. The local-context feature never reads `~/.grok/auth.json`, OAuth tokens, prompts, responses, or other Grok credential/session content.

A separate default-off EXPERIMENTAL/UNOFFICIAL OAuth weekly feature may, only after explicit consent, read the selected access token and expiry from fixed `~/.grok/auth.json`, perform one fixed weekly billing request, keep the token memory-only, and never display, log, store, diagnose, or export it. Manual weekly truth has precedence over experimental OAuth presentation.

Gemini ingestion accepts only the exact `antigravity-statusline.json` and `telemetry.log` filenames. Chat/session JSON is rejected before it is read.

## macOS Sandbox

The App Store version runs in the macOS sandbox. It reads only the folders you choose, read-only, and keeps that access across launches with security-scoped bookmarks. The version distributed outside the App Store is not sandboxed, so it can find the tools' usage files without asking for each folder.
