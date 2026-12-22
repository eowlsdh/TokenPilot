cask "tokenpilot" do
  version "1.0.0"
  sha256 "REPLACE_WITH_RELEASE_ZIP_SHA256"

  url "https://github.com/eowlsdh/TokenPilot/releases/download/v#{version}/TokenPilot.zip"
  name "TokenPilot"
  desc "Zero-cookie, pure-Swift macOS menu bar and CLI monitor for AI coding agents"
  homepage "https://github.com/eowlsdh/TokenPilot"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on macos: :sequoia

  app "TokenPilot.app"
  binary "#{appdir}/TokenPilot.app/Contents/MacOS/TokenMonitor", target: "tokenpilot"

  zap trash: [
    "~/Library/Application Support/TokenPilot",
    "~/Library/Preferences/com.tokenpilot.macos.plist",
    "~/Library/Saved Application State/com.tokenpilot.macos.savedState",
  ]

  caveats <<~EOS
    If this build is ad-hoc signed and not notarized, macOS blocks the first launch. To allow it,
    open TokenPilot.app once, then click Open Anyway in System Settings > Privacy & Security,
    or remove the quarantine attribute only if you verified the SHA-256 checksum:
      xattr -dr com.apple.quarantine "#{appdir}/TokenPilot.app"

    If `tokenpilot` hangs or opens the app instead of printing output, the bundle is still
    quarantined; run the xattr command above after verifying the checksum.

    The bundled CLI is available as `tokenpilot` (for example: `tokenpilot summary`, `tokenpilot statusline`).
  EOS
end
