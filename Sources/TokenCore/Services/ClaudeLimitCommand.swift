import Foundation

/// The commands a user pastes into Terminal to connect Claude Code's limits, and to disconnect them.
///
/// Connecting this way, the app does not open Claude Code's settings: a sandboxed build cannot, and the change
/// is made by the user's own shell. The status line gets TokenPilot's `capture` in front of whatever it ran before;
/// every other setting stays as it was.
public enum ClaudeLimitCommand {
    public static func connect(executable: String, language: TokenPilotLanguage) -> String {
        command(connectScript, executable: executable, arguments: [
            connectFilter,
            LedgerL10n.text("connect.done", language),
            LedgerL10n.text("connect.failed", language),
            LedgerL10n.text("connect.noJQ", language),
            LedgerL10n.text("connect.backup", language)
        ])
    }

    public static func disconnect(executable: String, language: TokenPilotLanguage) -> String {
        command(disconnectScript, executable: executable, arguments: [
            disconnectFilter,
            LedgerL10n.text("connect.undone", language),
            LedgerL10n.text("connect.failed", language),
            LedgerL10n.text("connect.noJQ", language),
            LedgerL10n.text("connect.notConnected", language)
        ])
    }

    /// Everything that varies is an argument, so neither script has to quote it. An app opened straight from
    /// a download runs from a temporary copy that is gone after it quits; the command names the real place.
    private static func command(_ script: String, executable: String, arguments: [String]) -> String {
        let path = executable.contains("/AppTranslocation/")
            ? "/Applications/TokenPilot.app/Contents/MacOS/\(URL(fileURLWithPath: executable).lastPathComponent)"
            : executable
        return (["/bin/sh", "-c"] + ([script, path] + arguments).map(quoted)).joined(separator: " ")
    }

    /// Backslashes leave the quotes as well: fish, unlike sh, reads them inside single quotes. By scalar, as
    /// the shell does, because a quote with a combining accent is a `Character` of its own.
    private static func quoted(_ text: String) -> String {
        "'" + text.unicodeScalars.map { $0 == "'" || $0 == "\\" ? "'\\\($0)'" : String($0) }.joined() + "'"
    }

    /// Lines are joined so that the command stays one line. `edit` writes the new settings next to the old ones
    /// and leaves those alone. The settings can hold keys, so every copy keeps their permissions; they can
    /// also be a link into someone's dotfiles, so the new file is for the link's target.
    private static let prelude = [
        #"umask 077; d="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"; f="$d/settings.json"; t="$f"; n=; b="#,
        #"stop() { [ -z "$n" ] || rm -f "$n"; printf "%s\n" "$1"; exit 1; }"#,
        #"j=/usr/bin/jq; [ -x "$j" ] || j=$(command -v jq) || stop "$4""#,
        #"edit() { [ ! -L "$f" ] || t=$(readlink -f "$f") && n="$t.tokenpilot-new" && cp -p "$t" "$n" && "$j" --arg app "$0" "$1" "$t" > "$n"; }"#
    ]

    /// The app has to answer before the settings change. Its answer also moves the settings window to "waiting".
    private static let connectScript = (prelude + [
        #"if [ -e "$f" ] || [ -L "$f" ]; then edit "$1" 2>/dev/null; else mkdir -p "$d" && n="$t.tokenpilot-new" && echo "{}" | "$j" --arg app "$0" "$1" > "$n"; fi || stop "$3""#,
        #"[ -s "$n" ] && printf "{}" | "$0" capture >/dev/null 2>&1 || stop "$3""#,
        #"if [ -e "$f" ]; then b="$f.tokenpilot-backup-$(date +%Y%m%d-%H%M%S)"; [ -e "$b" ] || cp -p "$f" "$b" || stop "$3"; fi"#,
        #"mv -f "$n" "$t" || stop "$3"; printf "%s\n" "$2"; [ -z "$b" ] || printf "%s\n" "$5" "$b""#
    ]).joined(separator: "; ")

    /// The filter prints nothing when there is no connection. The app forgets its reading either way, so that
    /// it stops saying "connected" after the settings were put back by hand.
    private static let disconnectScript = (prelude + [
        #"[ ! -e "$f" ] || edit "$1" 2>/dev/null || stop "$3""#,
        #"if [ -s "$n" ]; then mv -f "$n" "$t" || stop "$3"; m="$2"; else [ -z "$n" ] || rm -f "$n"; m="$5"; fi"#,
        #""$0" capture --forget >/dev/null 2>&1; printf "%s\n" "$m""#
    ]).joined(separator: "; ")

    /// The new command carries the status line it replaced in its last word, so connecting twice does not nest
    /// and disconnecting needs no other file.
    private static let definitions = [
        #"def connected: (.statusLine.command? // "") | test(" tokenpilot-connect [A-Za-z0-9+/=]+$");"#,
        #"def original: if connected then .statusLine.command | split(" ") | last | @base64d | fromjson else .statusLine end;"#
    ].joined(separator: " ")

    /// With a status line of the user's own, the capture runs beside it and cannot slow it down. The dot keeps
    /// a line break at the end of the input, which `$(…)` would drop and `read` needs.
    private static let connectFilter = [
        definitions,
        #"original as $o | ($app | @sh) as $a | .statusLine = (($o // {}) + {type: "command", command: ("/bin/sh -c " + (("#,
        #"if ($o.command // "") == "" then $a + " capture 2>/dev/null""#,
        #"else "in=$(cat; echo .); in=${in%.}; printf %s \"$in\" | " + $a + " capture >/dev/null 2>&1 & printf %s \"$in\" | /bin/sh -c " + ($o.command | @sh) end"#,
        #") | @sh) + " tokenpilot-connect " + ($o | tojson | @base64))})"#
    ].joined(separator: " ")

    private static let disconnectFilter = definitions
        + " if connected then original as $o | if $o == null then del(.statusLine) else .statusLine = $o end else empty end"
}
